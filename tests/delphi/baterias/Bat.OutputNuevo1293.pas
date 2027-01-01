unit Bat.OutputNuevo1293;

{ D18 de la 1.29.3 (caso de campo, 17-nov): delphi_paserver output devuelve todo lo que el programa escribio desde
  el arranque, sin nada que marque lo nuevo. Un agente leyo a las 20:23 una salida que a las 20:08 tenia 9 lineas y ya
  traia, mezclado con todo, lo que su app escribio tras uno de sus tres toques: no supo a cual correspondia. Ahora el
  servidor recuerda, por workspace y por trabajo y en memoria, hasta donde le enseno la salida (remote-run cuenta como
  primera lectura), y output dice lo nuevo desde entonces: lastReadAt, newLines y, desde la 1.29.4 (P4 = D34), UNA
  linea-frontera (RUN-034) DENTRO de "output", justo antes de lo nuevo; o que no hay nada nuevo (RUN-035). En la
  1.29.3 lo nuevo iba entero otra vez en newSinceLastRead, y output ya lo traia: el 57 % de lo que se mandaba.

  Sin PAServer: el banco de test_remoterun_out_1291 (paclient_stub.py arranca el lanzador de verdad; el "programa" es
  python con un guion que escribe en tandas segun aparecen dos ficheros de control).

    N0 control: remote-run de un trabajo que sigue vivo: su primera lectura, sin lastReadAt
    N1 output enseguida: nada nuevo (newLines 0, RUN-035) y lastReadAt (ROJO contra produccion: nada)
    N2 escribe dos lineas mas: la frontera va justo antes de ESAS dos, newLines 2, y no hay newSinceLastRead (ROJO
       contra la 1.29.3: las repetia en newSinceLastRead)
    N3 output otra vez: nada nuevo
    N4 acaba escribiendo una mas: el output del trabajo acabado la trae tras la frontera
    G1/G2 con mas de una cola: la frontera antes de las nuevas, o arriba si son mas de las que van
    J1-J3 command=jobs (1.29.4): los trabajos de ese proyecto y perfil, en orden; sin project, PAS-078
    N5 control: el remote-run de OTRO trabajo es su primera lectura: sin lastReadAt

  De tests\python\test_output_nuevo_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PROFILE = 'perfil';
  PROJNAME = 'Tandas';

type
  TOutputNuevo1293 = class(TPrueba)
  strict private
    Dproj: string;
    Job: string;
    function LasLineas(const ElTexto: TJson): TArray<string>;
    procedure Partido(out ASale1: TArray<string>; out ASale2: string; out ASale3: TArray<string>; const J: TJson);
    function PartidoTodo(const J: TJson): TArray<string>;
    function Salida: TJson;
  public
    procedure Mide; override;
  end;

function TOutputNuevo1293.LasLineas(const ElTexto: TJson): TArray<string>;
begin
  Result := LosQue(Lineas(ElTexto.Txt), function(const L: string): Boolean
begin
  Result := (L.Trim <> '');
end);
end;

{ (lo de antes, la frontera, lo de despues) de su output; frontera '' si no la hay. }
procedure TOutputNuevo1293.Partido(out ASale1: TArray<string>; out ASale2: string; out ASale3: TArray<string>; const J: TJson);

  function SinVacias(const A: TArray<string>): TArray<string>;
  begin
    Result := LosQue(A, function(const L: string): Boolean
      begin
        Result := L.Trim <> '';
      end);
  end;

begin
  ASale2 := FronteraDeSalida(J['output'].Txt, ASale1, ASale3);
  ASale1 := SinVacias(ASale1);
  ASale3 := SinVacias(ASale3);
end;

function TOutputNuevo1293.PartidoTodo(const J: TJson): TArray<string>;
begin
  var V1: TArray<string>;
  var V2: string;
  var V3: TArray<string>;
  Partido(V1, V2, V3, J);
  Result := [Junta(V1), V2, Junta(V3)];
end;

function TOutputNuevo1293.Salida: TJson;
begin
  Result := TJson.De(Llama('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', Job], 120));
end;

procedure TOutputNuevo1293.Mide;
begin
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
  var Segunda := Deploy + '\segunda.txt';
  var FIN := Deploy + '\fin.txt';
  // revisor del paisaje de la 1.29.3: con mas de una cola (256 KB) de salida, lo nuevo se media en caracteres de un texto que
  // es '...' + la cola, y la cola se desliza: dos lineas nuevas salian como "nada nuevo"
  var G2 := Deploy + '\grande2.txt';
  var G3 := Deploy + '\grande3.txt';
  var G4 := Deploy + '\grande4.txt';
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
  Arranca(Env, 300);
  // el "binario desplegado", que hace lo que le dice su argumento (en Python, el propio Python con un guion); espera a los ficheros
  // de su carpeta
  CopiaFichero(UnPrograma(Srv, Base + '\elprograma', PROJNAME, '''
    program Saluda;
    {$APPTYPE CONSOLE}
    uses
      System.SysUtils;

    procedure Di(const ATexto: string);
    begin
      Writeln(ATexto);
      Flush(Output);
    end;

    procedure EsperaA(const AFichero: string);
    begin
      while not FileExists(ExtractFilePath(ParamStr(0)) + AFichero) do
        Sleep(200);
    end;

    begin
      if ParamStr(1) = 'tandas.py' then
      begin
        Di('uno');
        EsperaA('segunda.txt');
        Di('dos');
        Di('tres');
        EsperaA('fin.txt');
        Di('cuatro');
      end
      else if ParamStr(1) = 'pocas.py' then
        Di('una')
      else if ParamStr(1) = 'grande.py' then
      begin
        for var I := 0 to 2999 do
          Writeln(Format('linea-%.4d ', [I]) + StringOfChar('x', 90));
        Di('fin-de-la-primera');
        EsperaA('grande2.txt');
        Di('nueva-1');
        Di('nueva-2');
        EsperaA('grande3.txt');
        for var I := 0 to 2999 do
          Writeln(Format('mas-%.4d ', [I]) + StringOfChar('y', 90));
        Di('tras-cola');
        EsperaA('grande4.txt');
      end;
    end.
    '''), Deploy + '\' + PROJNAME + '.exe');
  EscribeDos(Espera, '1');
  var J := TJson.De(Llama('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME +
    '.exe', 'args', 'tandas.py', 'timeoutms', 2000], 300));
  Borra(Espera);
  Job := IfThen(J['jobId'].Algo, J['jobId'].Txt, '');
  Check('N0 control: remote-run de un trabajo vivo es su primera lectura, sin lastReadAt', J['stillRunning'].Si and
    (Job <> '') and not J.Trae('lastReadAt') and MatchStr('uno', LasLineas(J['output'])), J.Txt);
  J := Salida;
  Check('N1 output enseguida: nada nuevo (newLines 0, RUN-035, sin frontera) y lastReadAt', J['stillRunning'].Si and
    J.Trae('lastReadAt') and (J['newLines'].Num = 0) and not J.Trae('newSinceLastRead') and (PartidoTodo(J)[1] = '') and
    Abre(J['newSinceLastReadNote'].Txt, SN_REMOTERUN_NADA_NUEVO_FMT), J.Txt);
  EscribeDos(Segunda, '1');
  Sleep(3000);
  J := Salida;
  var Antes: TArray<string>;
  var Frontera: string;
  var Despues: TArray<string>;
  Partido(Antes, Frontera, Despues, J);
  Check('N2 escribe dos lineas mas: la frontera justo antes de ESAS dos, newLines 2, y sin newSinceLastRead (ROJO ' +
      'contra la 1.29.3: las repetia)', Iguales(Antes, ['uno']) and Iguales(Despues, ['dos', 'tres']) and
    Frontera.Contains('2 new line') and (J['newLines'].Num = 2) and not J.Trae('newSinceLastRead') and
    not J.Trae('newSinceLastReadNote'), J.Txt);
  J := Salida;
  Check('N3 output otra vez: nada nuevo, sin frontera', (J['newLines'].Num = 0) and (PartidoTodo(J)[1] = '') and
    Iguales(LasLineas(J['output']), ['uno', 'dos', 'tres']), J.Txt);
  EscribeDos(FIN, '1');
  Sleep(3000);
  J := Salida;
  Check('N4 acaba con una linea mas: el output del trabajo acabado la trae tras la frontera', J['stillRunning'].No and
    (PartidoTodo(J)[2] = 'cuatro') and (J['newLines'].Num = 1), J.Txt);
  J := TJson.De(Llama('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe',
    'args', 'pocas.py', 'timeoutms', 60000], 300));
  Check('N5 control: el remote-run de OTRO trabajo es su primera lectura, sin lastReadAt', J['stillRunning'].No and
    not J.Trae('lastReadAt') and (PartidoTodo(J)[1] = ''), J.Txt);
  // command=jobs (B-jobs de la 1.29.4): la lista que D32 daba solo en una negativa
  var Otro := IfThen(J['jobId'].Algo, J['jobId'].Txt, '');
  var Jobs := TJson.De(Llama('delphi_paserver', ['command', 'jobs', 'name', PROFILE, 'project', Dproj], 60));
  var LaLista := Jobs['jobs'];
  Check('J1 command=jobs: los trabajos de ese proyecto y perfil, del mas antiguo al mas nuevo, y como se leen (ROJO ' +
      'contra la 1.29.3: PAS-001)', MatchStr(Job, LaLista.Textos) and MatchStr(Otro, LaLista.Textos) and
    (IndexStr(Job, LaLista.Textos) < IndexStr(Otro, LaLista.Textos)) and (LaLista.Textos[High(LaLista.Textos)] = Otro) and
    Abre(Jobs['note'].Txt, SN_PASERVER_JOBS_NOTE), Jobs.Txt);
  var R := Llama('delphi_paserver', ['command', 'jobs', 'name', PROFILE], 60);
  Check('J2 jobs sin project: PAS-078, que dice lo que falta', Es(R, SR_PASERVER_JOBS_NEEDS), Copy(R, 1, 300));
  R := Llama('delphi_paserver', ['command', 'jobs', 'name', PROFILE, 'project', Dproj, 'job', Otro], 60);
  Check('J3 jobs con job: no es suyo (PAS-051)', Es(R, SR_PASERVER_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 300));
  // con mas de una cola de salida (revisor del paisaje de la 1.29.3)
  EscribeDos(Espera, '1');
  J := TJson.De(Llama('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe',
    'args', 'grande.py', 'timeoutms', 6000], 300));
  Borra(Espera);
  Job := IfThen(J['jobId'].Algo, J['jobId'].Txt, '');
  Check('G0 control: un trabajo con mas de 256 KB de salida, vivo, y su salida va recortada', J['stillRunning'].Si and
    (Job <> '') and J['outputTruncated'].Si and MatchStr('fin-de-la-primera', LasLineas(J['output'])),
    DicDe(LosQue(J.Textos, function(const K: string): Boolean
begin
  Result := (K <> 'output');
end), function(K: string): string
begin
  Result := J.Debe(K).Txt;
end).Txt);
  EscribeDos(G2, '1');
  Sleep(3000);
  J := Salida;
  Partido(Antes, Frontera, Despues, J);
  Check('G1 dos lineas nuevas tras mas de una cola: la frontera justo antes de ESAS dos',
    Iguales(Despues, ['nueva-1', 'nueva-2']) and Iguales(Copy(Antes, Length(Antes) - 1, 1), ['fin-de-la-primera']) and
    (J['newLines'].Num = 2), DicDe(LosQue(J.Textos, function(const K: string): Boolean
begin
  Result := (K <> 'output');
end), function(K: string): string
begin
  Result := J.Debe(K).Txt;
end).Txt);
  EscribeDos(G3, '1');
  Sleep(4000);
  J := Salida;
  Partido(Antes, Frontera, Despues, J);
  Check('G2 mas de una cola entre dos lecturas: la frontera ARRIBA (todo lo que va es nuevo), la salida se dice cortada ' +
      'y newLines cuenta todas las nuevas', (Antes = nil) and (Frontera <> '') and
    Iguales(Copy(Despues, Length(Despues) - 1, 1), ['tras-cola']) and not MatchStr('nueva-2', Despues) and
    J['outputTruncated'].Si and (J['newLines'].Num(0) > Length(Despues)),
    DicDe(LosQue(J.Textos, function(const K: string): Boolean
begin
  Result := (K <> 'output');
end), function(K: string): string
begin
  Result := J.Debe(K).Txt;
end).Txt);
  EscribeDos(G4, '1');
  Sleep(3000);
  // acaba y se lee entero: su salida se borra del destino
  Salida;
end;

initialization
  Apunta('output_nuevo_1293', 'output dice lo nuevo desde la ultima lectura 1.29.3 (D18), con su frontera 1.29.4 (P4)',
    TOutputNuevo1293);

end.
