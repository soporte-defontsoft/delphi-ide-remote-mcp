unit Bat.Remoterun;

{ E2E battery for v0.47.0-beta - delphi_paserver command=remote-run: running
  a program ON THE TARGET through PAServer's file transport (paclient has no
  exec operation) sin NADA instalado alli: PAServer ARRANCA lo que se le sube.
  Desde 1.0.16 eso es el lanzador nativo (src/RunJob) y un fichero .job: un
  solo camino para Linux y Windows, sin shell.

  PAServer is NOT needed: paclient.exe is replaced by tests/python/paclient_stub.py
  (DELPHI_MCP_PACLIENT), which copies to a local folder playing the scratch dir
  and RUNS the real launcher (its Win64 build, the same source as the ELF a
  Linux gets). The server looks the launcher up in node\ next to its own exe,
  so the battery runs a COPY of the server from its temp folder with node\
  beside it - the build output stays untouched.

  De tests\python\test_remoterun.py. }

interface

implementation

uses
  Mld.Textos, System.SysUtils, Bat.Maquina, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts, FormRender.Textos;

{$TEXTBLOCK LF}

const
  PROFILE = 'perfil';
  PROJNAME = 'Saluda';
  PERFIL_LINUX = 'perfil-linux';

type
  TRemoterun = class(TPrueba)
  strict private
    Principal: TCliente;
    Python: string; // el programa que hace lo que su guion
    Dproj: string;
    Script: string;
    Env: TArray<string>;
    function Trabajos: TJson;
    function D32Ids(const ADice: string): TArray<string>;
    function ElUltimoDe(const ADice, AId: string): Boolean;
    function Ejecuta_(const LaLista: string; const Proyecto: string): string;
  public
    procedure Mide; override;
  end;

{ Los que lista jobs; None si no contesta su lista - una negativa no es "ninguno", y con [] en su lugar el check de abajo pasaba tambien con jobs negado (revisor de baterias de la 1.38) }
function TRemoterun.Trabajos: TJson;
begin
  var J := TJson.De(Principal.Call('delphi_paserver', ['command', 'jobs', 'name', PROFILE, 'project', Dproj], 60));
  if J['jobs'].EsLista then
    Result := J['jobs']
  else
    Result := TJson.De('');
end;

function TRemoterun.D32Ids(const ADice: string): TArray<string>;
begin
  var Lista := PrimerGrupo(ADice, PatronDeFormato(SF_REMOTERUN_TRABAJOS_FMT));
  Result := nil;
  if Lista <> '' then
    Result := Lista.Split([', ']);
end;

function TRemoterun.ElUltimoDe(const ADice, AId: string): Boolean;
begin
  var Ids := D32Ids(ADice);
  Result := (Ids <> nil) and (Ids[High(Ids)] = AId);
end;

function TRemoterun.Ejecuta_(const LaLista: string; const Proyecto: string): string;
begin
  var S: TCliente := Arranca(Env + ['DELPHI_MCP_REMOTE_RUN_PROJECTS=' + LaLista], 120, '', '', 'id4');
  Result := S.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Proyecto, 'exe', PROJNAME + '.exe',
    'args', Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  Cierra(S);
end;

const
  { El "binario desplegado": hace lo que haria Python con el guion que le nombran (una bateria no puede pedir un Python a la maquina de destino). }
  FUENTE = '''
    program Saluda;
    {$APPTYPE CONSOLE}
    uses
      Winapi.Windows, System.SysUtils, System.StrUtils, System.IOUtils;
    function Repr(const AQue: string): string;
    begin
      Result := (if AQue.Contains(#39) and not AQue.Contains('"') then '"' + AQue + '"' else #39 + AQue + #39);
    end;
    begin
      var Guion := ExtractFileName(ParamStr(1).Replace('/', #92));
      if Guion = 'run.py' then
      begin
        var Todo := '';
        for var I := 2 to ParamCount do
          Todo := Todo + IfThen(Todo <> '', ', ') + Repr(ParamStr(I));
        Writeln('hola desde el target, args= [' + Todo + ']');
        Writeln('modo=', GetErrorMode);
        Halt(7);
      end
      else if Guion = 'testigo.py' then
        TFile.WriteAllText(ParamStr(2), GetErrorMode.ToString)
      else if Guion = 'lento.py' then
      begin
        Writeln('arrancando');
        Flush(Output);
        Sleep(30000);
      end
      else if Guion = 'tarde.py' then
      begin
        Writeln('antes del plazo');
        Flush(Output);
        Sleep(25000);
        Writeln('DESPUES-DEL-PLAZO');
        Halt(3);
      end
      else if Guion = 'sale139.py' then
      begin
        Writeln('antes de la senal');
        Halt(139);
      end
      else
        Halt(2);
    end.
    ''';

procedure TRemoterun.Mide;
var
  Cmd: string;
  Err: TJson;
begin
  // the server under test: a copy with node\\ (the launchers) beside it
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // Cuanto espera el stub a que el trabajo remate antes de devolver el control (sin el fichero, 20 s). Va por FICHERO: el stub
  // hereda el entorno del servidor, no el de la bateria, y el os.environ que se ponia aqui despues de arrancarlo no le llegaba
  // nunca (medido 2026-09-26).
  var Espera := Scratch + '\_espera';
  // the deploy folder the server derives: <windows user>-<profile>/<Project>/
  // the runner's root IS the profile scratch folder (that is where _mcp-runner lives), so a deploy sits at
  // <scratch>/<Project>/ - measured end to end against a real PAServer 2026-08-25
  var Deploy := Scratch + '\' + PROJNAME;
  CreaCarpeta(Deploy);
  // la salida y el pid de los trabajos, en su HERMANA (W16 de la 1.35: un deploy reescribe la del proyecto)
  var Jobs := Deploy + '.jobs';
  // the "deployed binary": a real native executable (python itself, copied), so the runner's ELF/PE check passes; it prints
  // and exits 7 through a wrapper
  var APP := Deploy + '\' + PROJNAME + '.exe';
  Script := Deploy + '\run.py';
  Escribe(Script, Crlf('''
    import sys, ctypes
    print("hola desde el target, args=", sys.argv[1:])
    print("modo=%d" % ctypes.windll.kernel32.GetErrorMode())
    sys.exit(7)

    '''));
  // a script sitting in the same folder: must be REFUSED (not a native binary) the project on THIS server (remote-run takes
  // the .dproj, not a path)
  var Prjdir := Base + '\proj';
  CreaCarpeta(Prjdir);
  Dproj := Prjdir + '\' + PROJNAME + '.dproj';
  Escribe(Dproj, Crlf('<Project/>'));
  // su .deployproj lista, para Win64, los dos ficheros con los que se miden las barreras del LANZADOR (uno que no esta en el
  // destino y un script): desde la 1.22.2 exe= solo vale lo que el proyecto despliega (PAS-063, antes) A4 del revisor del
  // paisaje de la 1.27: para Linux64 despliega Eco (en un destino Linux, eco es OTRO fichero)
  var Desplegados := '';
  for var N in ['noexiste.exe', 'run.py', '@kill', 'Eco.exe'] do
    Desplegados := Desplegados + Format('        <DeployFile Include="%s"><RemoteDir>Saluda\</RemoteDir><RemoteName>%s</RemoteName>' +
      '<DeployClass>File</DeployClass></DeployFile>'#10, [N, N]);
  Escribe(Prjdir + '\' + PROJNAME + '.deployproj',
    Crlf('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'    <ItemGroup ' +
        'Condition="''$(Platform)''==''Win64''">'#10 +
    Desplegados + '''
        </ItemGroup>
        <ItemGroup Condition="'$(Platform)'=='Linux64'">
            <DeployFile Include="Eco"><RemoteDir>Saluda\</RemoteDir><RemoteName>Eco</RemoteName><DeployClass>File</DeployClass></DeployFile>
        </ItemGroup>
    </Project>

    '''));
  // paclient stub: a .cmd that calls python on the stub script fuera de la jaula: desde la 1.27 no se lanza de donde la sesion
  // escribe
  var Stub := PaclientFalso;
  Env := ['DELPHI_MCP_ROOTS='];
  Env := Env + ['DELPHI_MCP_ROOTS=' + Base];
  Env := Env + ['DELPHI_MCP_PACLIENT=' + Stub];
  Env := Env + ['MCP_STUB_SCRATCH=' + Scratch];
  // el gemelo Win64 del lanzador que corre el stub
  Env := Env + ['MCP_STUB_RUNJOB_EXE=' + RunjobEXE];
  // v0.48.1: remote execution is opt-in
  Env := Env + ['DELPHI_MCP_ALLOW_REMOTE_RUN=1'];
  // v0.98: lista vacia = NADA (fail closed); desde la 1.22.2 la entrada es la RUTA del .dproj (un nombre no autoriza)
  Env := Env + ['DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Dproj];
  Env := Env + ['DELPHI_MCP_DESKTOP_HOSTS=*'];
  // APPDATA de prueba con el perfil FALSO (mc.appdata_perfil, un solo sitio): los hijos (el stub de paclient, msbuild) lo
  // heredan; la puerta ProfileHostDenido (fail-closed desde 1.15.1) encuentra 'perfil' con host 127.0.0.1, y ese host es del
  // perfil FALSO -de ninguno real-, lo que el control positivo comprueba.
  var Ad := AppdataPerfil(Base, PROFILE, '127.0.0.1');
  var Host := '127.0.0.1';
  Env := Env + ['APPDATA=' + Ad];
  Env := Env + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  // A4 del revisor del paisaje de la 1.27: un perfil Linux64 en el MISMO APPDATA de prueba (y el mismo host), para los nombres
  // en un destino que distingue mayusculas
  AppdataPerfil(Base, PERFIL_LINUX, '127.0.0.1', 'Linux64');
  Principal := Arranca(Env, 120, '', '', 'rr');
  Python := UnPrograma(Principal, Base + '\elprograma', PROJNAME, FUENTE);
  CopiaFichero(Python, APP);
  // the opt-in switch (a server without AllowRemoteRun)
  var SrvOff: TCliente := Arranca(Env + ['DELPHI_MCP_ALLOW_REMOTE_RUN='], 120, '', '', 'off');
  // 1) needs name+exe
  var R := Principal.Call('delphi_paserver', ['command', 'remote-run']);
  Check('sin name/exe rechazado', Rechazado(R) and Es(R, SR_PASERVER_RUN_NEEDS), Copy(R, 1, 150));
  // 2) A4 de la 1.27: la lista negra de metacaracteres de shell se quito (no hay shell: el .job va al argv del lanzador;
  // abajo, A4, llegan literales). Lo que el fichero de trabajo NO lleva es un salto de linea dentro de un argumento: se
  // cambiaba en silencio por un espacio; ahora RUN-026, sin lanzar nada
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'args', '"uno'#10'dos" tres']);
  Check('A4 un salto de linea dentro de un argumento: RUN-026, sin lanzar nada', Rechazado(R) and Es(R, SR_RUN_ARG_SALTO_FMT),
    Copy(R, 1, 250));
  // 2b) revisor del paisaje de la 1.27: el paclient que tocaria esta en una carpeta donde la sesion escribe (aqui su raiz): no
  // se lanza, y lo dice (RUN-027) - antes decia que la instalacion no trae paclient
  var Dentro_ := Base + '\paclient-dentro.cmd';
  // (revisor de baterias de la 1.27) un paclient INERTE que deja una marca si alguien lo lanza: el check miraba solo el
  // codigo, y una puerta que dijera RUN-027 DESPUES de lanzarlo seguia verde
  var Marca := Base + '\paclient-dentro.lanzado';
  Escribe(Dentro_, Format('@echo lanzado> "%s"'#13#10, [Marca]), Ansi);
  var SrvDentro: TCliente := Arranca(Env + ['DELPHI_MCP_PACLIENT=' + Dentro_], 120, '', '', 'pac-dentro');
  R := SrvDentro.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe',
    'timeoutms', 20000]);
  Cierra(SrvDentro);
  Check('RUN-027 un paclient en una carpeta de la jaula no se lanza, y se dice', Es(R, SR_PACLIENT_DONDE_ESCRIBE_FMT) and
    not Existe(Marca), Dice([Copy(R, 1, 300), Existe(Marca)]));
  // 3) happy path exe=<nombre simple> de la MISMA carpeta de despliegue (en Linux el binario no lleva extension y basta
  // project; aqui el "binario" es un .exe de Windows)
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe', 'args',
    Format('"%s" uno dos', [Script.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  var J: TJson;
  J := TJson.De(R);
  Check('exitCode del programa (7)', J['exitCode'].Num = 7, Copy(R, 1, 300));
  Check('output capturado', J['output'].Trae('hola desde el target'), Copy(R, 1, 300));
  // 3b) J18 del revisor del paisaje de la 1.28: sin exe=, el binario por EL nombrador (NombreDelBinario, con el OutputExt del
  // proyecto); era el nombre del proyecto a secas y en Windows el lanzador adivinaba el .exe. El .exe se aparta mientras
  // tanto: con el build de antes, "Saluda" -> Saluda.exe no esta y no corre nada
  var Aparte := APP + '.aparte';
  var BIN := Deploy + '\' + PROJNAME + '.bin';
  Escribe(Dproj, Crlf('<Project><PropertyGroup><OutputExt>bin</OutputExt></PropertyGroup></Project>'));
  CopiaFichero(APP, BIN);
  Renombra(APP, Aparte);
  var R18: string;
  try
    // (con nombres propios: los checks de mas abajo leen la r y la j del camino feliz; con la r de aqui el del modo sin cuadro
    // pasaba por casualidad con el build nuevo y caia con el viejo, medido el 7-nov-2026)
    R18 := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'args',
      Format('"%s" uno dos', [Script.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  finally
    Renombra(Aparte, APP);
    Borra(BIN);
    Escribe(Dproj, Crlf('<Project/>'));
  end;
  var J18: TJson;
  J18 := TJson.De(R18);
  Check('J18 sin exe=: corre <proyecto>.<OutputExt> (Saluda.bin), no el nombre a secas', (J18['exitCode'].Num = 7) and
    J18['output'].Trae('hola desde el target'), Copy(R18, 1, 300));
  // Control POSITIVO: con RemoteHosts a OTRO host, remote-run al MISMO perfil se deniega NOMBRANDO 127.0.0.1 - el host del
  // perfil FALSO. Prueba que la puerta leyo ESTE perfil (del APPDATA de prueba), no el real (donde 'perfil' no existe), y que
  // compara el host del perfil contra RemoteHosts.
  var SrvOtro: TCliente := Arranca(Env + ['DELPHI_MCP_REMOTE_HOSTS=10.1.2.3'], 120, '', '', 'otrohost');
  var Ro := SrvOtro.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME +
    '.exe', 'timeoutms', 20000]);
  Check('control positivo: la puerta leyo el perfil FALSO (deniega nombrando su 127.0.0.1)',
    Es(Ro, SR_PASERVER_HOST_DENIED_FMT) and Ro.Contains('127.0.0.1'), Copy(Ro, 1, 300));
  Cierra(SrvOtro);
  // 1.7.11: el programa nace en modo SIN cuadro de error aunque el lanzador no lo tenga: se lo fija el. En un destino el
  // lanzador nace de PAServer, que corre en modo 0 (medido contra uno de verdad); aqui nace del anfitrion de WMI (asi lo
  // arranca el stub, para sacarlo del Job del servidor). Primero se MIDE con que modo nace lo que crea WMI en esta maquina: si
  // trajese la mascara, el check de debajo pasaria heredando y no mediria nada.
  var Testigo := Base + '\testigo.py';
  var TOUT := Base + '\testigo.txt';
  Escribe(Testigo, Crlf('import ctypes, sys'#10'open(sys.argv[1], "w").write(str(ctypes.windll.kernel32.GetErrorMode()))'#10));
  Ejecuta(['powershell', '-NoProfile', '-NonInteractive', '-Command',
    Format('$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{CommandLine=''"%s" "%s" ' +
        '"%s"''}; exit $r.ReturnValue', [Python, Testigo, TOUT])]);
  for var X := 0 to 199 do
  begin
    if Existe(TOUT) and (Length(Crudo(TOUT)) <> 0) then
      Break;
    Sleep(100);
  end;
  var Wmi := -1;
  if Existe(TOUT) then
    Wmi := StrToIntDef(Texto(TOUT).Trim, -1);
  Check('(preparacion) lo que crea el anfitrion de WMI -de el nace el lanzador en esta bateria- NO trae la mascara 0x2 ' +
      'del modo sin cuadro', (Wmi >= 0) and (Wmi and 2 = 0),
    Format('modo=%s (-1 = WMI no lanzo el testigo en 20 s: sin saber con que modo nace el lanzador, el check de ' +
        'debajo no mide)', [IntToStr(Wmi)]));
  // ...y lo dice el propio programa, con GetErrorMode
  var Modo := StrToIntDef(PrimerGrupo(J['output'].Txt, 'modo=(\d+)'), -1);
  Check('el programa lanzado en el destino corre en modo SIN cuadro de error (mascara 0x2), con el lanzador nacido en ' +
      'un modo sin ella', (Modo >= 0) and (Modo and 2 = 2), Format('modo=%d | %s', [Modo, Copy(R, 1, 200)]));
  Check('note explica el mecanismo', Es(J['note'].Txt, SN_REMOTERUN_NOTE), Copy(R, 1, 200));
  // v1.0.16: el lanzador cuenta el entorno grafico y el servidor lo traduce. El que corre aqui es el de Windows, que dice en
  // que SESION corre (la 0, de los servicios, no tiene escritorio); y la linea ___ENV= que lo trae nunca llega al output del
  // programa.
  Check('graphicalEnv: el resultado dice en que sesion de Windows corrio el programa',
    Es(J['graphicalEnv'].Txt, SN_REMOTERUN_ENV_WIN_FMT) or Es(J['graphicalEnv'].Txt, SN_REMOTERUN_ENV_WIN0), Copy(R, 1, 300));
  Check('graphicalEnv: la linea ___ENV= no se cuela en el output', not J['output'].Trae('___ENV'), Copy(R, 1, 300));
  // v0.85: two agents firing in the same millisecond used to collide on a timestamp-only jobId; now it carries a GUID fragment
  Check('jobId lleva fragmento GUID (timestamp-only colisionaba)',
    EsSelloUnico(J['jobId'].Txt), J['jobId'].Txt);
  // 3b) CADA argumento llega al programa TAL CUAL, como argv. Hasta 1.0.15 iban por un /bin/sh y el filtro de metacaracteres
  // lo ponia quien llama (medido contra un Fedora el 2026-09-21: un texto con parentesis rompio la sintaxis del guion). Desde
  // 1.0.16 no hay shell: van del .job al argv del lanzador. Aqui se mide el punto unico: parentesis, asterisco, almohadilla,
  // virgulilla y comilla simple tienen que llegar LITERALES, y las comillas dobles siguen agrupando.
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe', 'args',
    Format('"%s" (a) * #b ~ it''s "dos palabras"', [Script.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  J := TJson.De(R);
  var Sale := J['output'].Txt;
  Check('argumentos blindados: ( ) * # ~ y la comilla simple llegan literales',
    TraeTodas(Sale, ['''(a)''', '''*''', '''#b''', '''~''', '"it''s"']), Copy(R, 1, 400));
  Check('...y las comillas dobles siguen agrupando un argumento con espacios', Sale.Contains('''dos palabras'''),
    Copy(R, 1, 400));
  // C (revisor del paisaje de la 1.26): el lanzador de un destino Windows componia la linea con las reglas del CRT de C
  // (EnComillas), y un programa Delphi la lee con ParamStr, que no tiene escapes: una barra final se doblaba. Una comilla no
  // la puede recibir: se niega antes de lanzar. Con un eco Delphi de verdad (el de arriba es Python, que lee como el CRT y no
  // lo podia ver)
  var Ecodir := Base + '\eco';
  Principal.Call('delphi_create', ['kind', 'project-console', 'name', 'Eco', 'dir', Ecodir]);
  Escribe(Ecodir + '\Eco.dpr', 'program Eco;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'var'#13#10'  I: ' +
      'Integer;'#13#10#13#10'begin'#13#10'  for I := 1 to ParamCount do'#13#10'    Writeln(''['' + ParamStr(I) + ' +
      ''']'');'#13#10'end.'#13#10);
  var Rb := Principal.Call('delphi_build', ['project', Ecodir + '\Eco.dproj', 'platform', 'Win64', 'config', 'Release'], 300);
  var Jb: TJson;
  Jb := TJson.De(Rb);
  Check('C fixture: el eco Delphi compila', Jb['success'].Si, Copy(Rb, 1, 300));
  if Jb['success'].Si then
    CopiaFichero(Ecodir + '\Win64\Release\Eco.exe', Deploy + '\Eco.exe');
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', 'Eco.exe', 'args',
    '"una carpeta\\" fin', 'timeoutms', 30000], 180);
  Sale := TJson.De(R)['output'].Txt;
  Check('C una barra final en un argumento con espacios llega a un programa Delphi tal cual, no doblada',
    Sale.Contains('[una carpeta\]') and Sale.Contains('[fin]'), Copy(R, 1, 400));
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', 'Eco.exe', 'args',
    '"di \"hola\""', 'timeoutms', 30000], 180);
  Check('C ...y un argumento con una comilla, que un programa Delphi no puede recibir, se niega sin lanzar nada',
    Rechazado(R) and Es(R, SR_RUN_ARG_COMILLA_FMT), Copy(R, 1, 400));
  // B7 del revisor del paisaje de la 1.27: RUN-025 dice CUAL no llega (CaracterQueNoLlega), como TEST-037, PAS-019 y DSGN-065
  // (ROJA contra c582da0: no lo decia)
  Check('C RUN-025 nombra el caracter que no llega (U+0022)', R.Contains('U+0022'), Copy(R, 1, 400));
  // ...por SU juez, el de LlegaAParamStr: un tabulador si llega al programa del agente, asi que con uno delante de la comilla
  // se nombra la comilla (con el juez de los valores de la casa saldria U+0009)
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', 'Eco.exe', 'args',
    '"a'#9'b \"c\""', 'timeoutms', 30000], 180);
  Check('C RUN-025 con un tabulador y una comilla nombra la comilla, no el tabulador (que si llega)',
    Es(R, SR_RUN_ARG_COMILLA_FMT) and R.Contains('U+0022') and not R.Contains('U+0009'), Copy(R, 1, 400));
  // C7 (revisor del paisaje del cierre de la 1.26): un argumento VACIO tampoco lo recibe: GetParamStr se salta un "" y los de
  // detras se corren uno (medido en System.pas, y con este eco contra p127n: 'a "" b' llegaba [a][b])
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', 'Eco.exe', 'args',
    'a "" b', 'timeoutms', 30000], 180);
  Check('C7 ...ni un argumento vacio, que ParamStr se salta y corre los de detras: se niega sin lanzar nada', Rechazado(R) and
    Es(R, SR_RUN_ARG_COMILLA_FMT), Copy(R, 1, 400));
  Check('C7 RUN-025 dice que ese argumento va vacio (B7; ROJA contra c582da0)', R.Contains(SF_RUN_ARG_VACIO), Copy(R, 1, 400));
  // A4 de la 1.27 (decision de David: quitar la lista negra de shell de run): sin shell en ningun sitio, lo que un shell
  // leeria llega LITERAL al programa (ROJA contra la 1.26.1: SR_SHELL_META_FMT)
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', 'Eco.exe', 'args',
    'a;b "c | d" e&f $HOME `x` <y> 1>2', 'timeoutms', 30000], 180);
  Sale := TJson.De(R)['output'].Txt;
  Check('A4 ; | & $ ` < > llegan literales a un programa Delphi: no hay shell que los lea',
    TraeTodas(Sale, ['[a;b]', '[c | d]', '[e&f]', '[$HOME]', '[`x`]', '[<y>]', '[1>2]']), Copy(R, 1, 400));
  // 4) exe fuera de la scratch -> runnerError
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', '..\..\fuera.exe',
    'timeoutms', 20000]);
  J := TJson.De(R);
  Check('exe con separadores rechazado por el server', Rechazado(R) and Es(R, SR_PASERVER_RUN_EXENAME), Copy(R, 1, 250));
  // V196 de la 1.23.1: un fichero DESPLEGADO llamado "@kill" (el .deployproj lo lista) no es la orden de matar del lanzador:
  // iba en la linea del binario del .job y mataba un trabajo de la carpeta sin TrabajoNuestro
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', '@kill', 'args',
    '20260101-000000-abcd', 'timeoutms', 20000], 180);
  Check('V196 exe=@kill desplegado: negado como orden del lanzador (RUN-024), nada corre', Rechazado(R) and
    Es(R, SR_PASERVER_RUN_EXE_RESERVADO_FMT), Copy(R, 1, 250));
  // V197: un perfil o un dispositivo que empieza por "-" iria SOLO en la linea de paclient / adb
  R := Principal.Call('delphi_paserver', ['command', 'test-connection', 'name', '-x']);
  Check('V197 perfil "-x": negado por su forma (PAS-015)', Rechazado(R) and Es(R, SR_PASERVER_NAME_FMT), Copy(R, 1, 250));
  R := Principal.Call('delphi_adb', ['command', 'devices', 'device', '-x']);
  Check('V197 dispositivo "-x": negado por su forma, antes de la lista', Rechazado(R) and Es(R, SR_ADB_TARGET_FMT),
    Copy(R, 1, 250));
  // 5) exe inexistente -> runnerError
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', 'noexiste.exe',
    'timeoutms', 20000], 180);
  J := TJson.De(R);
  // la negativa del lanzador va en "error" (salia en "output" de un exito)
  Check('exe inexistente en target', Abre(J['error'].Txt, SR_JOB_NO_EXISTE_FMT), Copy(R, 1, 250));
  // 5b) un SCRIPT de la misma carpeta de despliegue: rechazado (no es nativo)
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', 'run.py', 'timeoutms',
    20000], 180);
  J := TJson.De(R);
  Check('script en la carpeta de deploy rechazado (solo binario nativo)',
    Abre(J['error'].Txt, SR_JOB_NO_EJECUTABLE_NATIVO_FMT), Copy(R, 1, 300));
  // 5c) proyecto inexistente
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Prjdir + '\NoHay.dproj']);
  Check('proyecto inexistente rechazado', Rechazado(R) and Es(R, SR_PASERVER_RUN_NOPROJ_FMT), Copy(R, 1, 200));
  // 5c2) la CARPETA del proyecto: el LSP-016 nombra su .dproj (1.33, banco de descripciones: el modelo pasaba la carpeta y
  // gastaba turnos buscando el .dproj); y <carpeta>.dproj, que no existe, lo nombra en su carpeta
  var ENElla := TrozoDeFormato(SF_LSP_IS_FOLDER_EN_ELLA_FMT, 0).Trim;
  var ENSUCarpeta := TrozoDeFormato(SF_NO_EXISTE_EN_SU_CARPETA_FMT, 0).Trim;
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Prjdir]);
  Check('5c2 la carpeta del proyecto: LSP-016 que nombra su .dproj', Abre(R, SR_LSP_IS_FOLDER_FMT) and R.Contains(ENElla) and
    R.Contains(PROJNAME + '.dproj'), Copy(R, 1, 300));
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Prjdir + '.dproj']);
  Check('5c2 ...y <carpeta>.dproj, que no existe: NOT_FOUND con el .dproj de esa carpeta',
    Abre(R, SR_PASERVER_RUN_NOPROJ_FMT) and R.Contains(ENSUCarpeta) and R.Contains(PROJNAME + '.dproj'), Copy(R, 1, 300));
  // 5d) proyecto fuera de la jaula
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', 'C:\Windows\x.dproj']);
  Check('proyecto fuera de la jaula rechazado', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 200));
  // 6) un programa que NO termina: sigue vivo y devuelve su salida PARCIAL. Es el cambio de fondo al retirar el runner
  // (19-sep-2026): antes se mataba al expirar el plazo y te quedabas sin proceso Y sin resultado; una aplicacion con ventana
  // esta justo para quedarse.
  var Lento := Deploy + '\lento.py';
  var ProgramaLento: TArray<string> := ['import sys, time', 'print("arrancando", flush=True)', 'time.sleep(30)'];
  Escribe(Lento, Crlf(string.Join(#10, ProgramaLento)));
  // el stub no espera a que remate
  EscribeDos(Espera, '3');
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe', 'args',
    'lento.py', 'timeoutms', 4000], 180);
  J := TJson.De(R);
  Check('no termina: stillRunning en vez de matarlo', J['stillRunning'].Si, Copy(R, 1, 300));
  Check('no termina: devuelve la salida PARCIAL', J['output'].Trae('arrancando'), Copy(R, 1, 300));
  Check('no termina: lo dice sin hablar de errores', Es(J['stillRunningNote'].Txt, SN_REMOTERUN_TIMEOUT_FMT), Copy(R, 1, 300));
  // 1.5.0: la salida de un programa que SIGUE vivo se queda en el target, y lo que escriba despues se lee con command=output
  // (antes se borraba al volver: el AV de una app real tras el login solo se veia en el journal de Zorin).
  var Job6 := J['jobId'].Txt;
  var Out6 := Jobs + '\' + Job6 + '.out';
  Check('no termina: su salida SE QUEDA en el target para leerla despues', TFile.Exists(Out6),
    Junta((if TDirectory.Exists(Jobs) then Nombres(Jobs) else Nombres(Deploy))));
  // 1.29.4 (fila 13 de la revision de mensajes): UNA nota con la plantilla de output y kill y el .dproj de verdad; killNote,
  // outputNote y la nota de RUN-017 ya no van
  var Nota := J['stillRunningNote'].Txt;
  Check('no termina: UNA nota dice como leerla y pararla, con su job y su .dproj (ROJO contra la 1.29.3)',
    Nota.Contains('command=output') and Nota.Contains('command=kill') and Nota.Contains(Job6) and
    Nota.Contains(PROJNAME + '.dproj') and not J.Trae('outputNote') and not J.Trae('killNote') and not J.Trae('note'),
    Copy(R, 1, 700));
  R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', Job6], 120);
  var Jo: TJson;
  Jo := TJson.De(R);
  Check('output con el programa vivo: lo que lleva, stillRunning=true, y la salida sigue alli', Jo['stillRunning'].Si and
    Jo['output'].Trae('arrancando') and TFile.Exists(Out6), Copy(R, 1, 300));
  Borra(Espera);
  // 6b) kill: el trabajo vivo se mata por su .pid; y SIN .pid (un deploy fallido borra la carpeta antes de rendirse en el
  // vigia, medido 2026-09-23 en una maquina de la red con dos GUI huerfanas) el vigia lleva el pid en su NOMBRE
  // (<job>.wait.<pid>.exe) y kill lo saca de ahi. El stub corre el lanzador REAL de Windows, asi que esto mide el binario que
  // viaja en node\.
  Job6 := J['jobId'].Txt;
  R := Principal.Call('delphi_paserver', ['command', 'kill', 'name', PROFILE, 'project', Dproj, 'job', Job6], 180);
  J := TJson.De(R);
  Check('kill: mata el trabajo vivo por su .pid', J['killed'].Si and Es(J['output'].Txt, SK_JOB_TERMINADO_EL_TRABAJO_FMT) and
    J['output'].Trae('.pid'), Copy(R, 1, 900));
  R := Principal.Call('delphi_paserver', ['command', 'kill', 'name', PROFILE, 'project', Dproj, 'job', Job6], 180);
  J := TJson.De(R);
  Check('kill: repetido, ya no hay trabajo (killed=false, sin error)', J['killed'].No and
    Es(J['output'].Txt, SN_JOB_NINGUN_TRABAJO_VIVO_FMT), Copy(R, 1, 300));
  // revisor del paisaje de la 1.29.3: el ayudante que mata (@kill) es trabajo del SERVIDOR, nadie tiene su id
  // (AGuardaSiSigue=False). Su jobId salia en la respuesta de kill junto a job, y la lista de los que valen (D32) lo daba como
  // un trabajo de este proyecto: medido, tras un kill la lista acababa en el id del ayudante
  Check('kill: la respuesta no da el id del ayudante que mata, solo job (el matado) (ROJO sin el arreglo)',
    not J.Trae('jobId') and not J.Trae('killNote') and not J.Trae('outputNote') and (J['job'].Txt = Job6), Copy(R, 1, 400));
  R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', TRABAJO_AJENO], 120);
  var LosQueValen := D32Ids(R);
  Check('kill: tras dos kill, la lista de los que valen acaba en el matado, sin los ayudantes (ROJO sin el arreglo)',
    (LosQueValen <> nil) and (LosQueValen[High(LosQueValen)] = Job6),
    Copy(R, 1, 600));
  // el vigia remata la salida del matado con su ___RC: output la lee entera y la borra
  var Dl := Segundos + 20;
  while True do
  begin
    R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', Job6], 120);
    Jo := TJson.De(R);
    if not Jo['stillRunning'].Si or (Segundos > Dl) then
      Break;
    Sleep(1000);
  end;
  Check('output tras kill: terminado, con su codigo y lo que escribio', Jo['stillRunning'].No and Jo.Trae('exitCode') and
    Jo['output'].Trae('arrancando'), Copy(R, 1, 300));
  Check('output leido entero: la salida se BORRA del target (como el buzon)', not Existe(Out6), Junta(Nombres(Jobs)));
  R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', Job6], 120);
  Jo := TJson.De(R);
  Check('output otra vez: ya no hay nada, y lo dice', Jo['success'].No and Es(Jo['error'].Txt, SR_REMOTERUN_NO_OUTPUT_FMT),
    Copy(R, 1, 300));
  R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', '..\x']);
  Check('output: un job que no es un id de este servidor se rechaza', Rechazado(TJson.De(R)['error'].Txt) and
    Es(R, SR_REMOTERUN_BADJOB), Copy(R, 1, 200));
  R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj]);
  Check('output sin job: RECHAZADO, y dice que le falta', Rechazado(R) and Es(R, SR_PASERVER_JOB_NEEDS_FMT) and
    R.Contains('output'), Copy(R, 1, 200));
  // 6c) EL caso: un programa que escribe DESPUES de que vuelva su remote-run y termina con un codigo. Antes eso se escribia en
  // un fichero ya borrado.
  var Tarde := Deploy + '\tarde.py';
  Escribe(Tarde, Crlf('''
    import sys, time
    print("antes del plazo", flush=True)
    time.sleep(25)
    print("DESPUES-DEL-PLAZO", flush=True)
    sys.exit(3)

    '''));
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe', 'args',
    'tarde.py', 'timeoutms', 2000], 180);
  J := TJson.De(R);
  var Job6c := J['jobId'].Txt;
  Check('tarde: vuelve vivo, con lo de antes del plazo y nada de despues', J['stillRunning'].Si and
    J['output'].Trae('antes del plazo') and not J['output'].Trae('DESPUES'), Copy(R, 1, 300));
  Dl := Segundos + 45;
  while True do
  begin
    Sleep(2000);
    R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', Job6c], 120);
    Jo := TJson.De(R);
    if not Jo['stillRunning'].Si or (Segundos > Dl) then
      Break;
  end;
  Check('tarde: output trae lo escrito DESPUES del plazo y su codigo de salida (3)', Jo['stillRunning'].No and
    Jo['output'].Trae('DESPUES-DEL-PLAZO') and (Jo['exitCode'].Num = 3), Copy(R, 1, 300));
  Check('tarde: leida entera, borrada', not Existe(Jobs + '\' + Job6c + '.out'), Junta(Nombres(Jobs)));
  EscribeDos(Espera, '3');
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe', 'args',
    'lento.py', 'timeoutms', 4000], 180);
  J := TJson.De(R);
  Borra(Espera);
  var Job6b := J['jobId'].Txt;
  var Pidf := Jobs + '\' + Job6b + '.pid';
  var Vigias := LosQue(Nombres(Deploy), function(const F: string): Boolean
    begin
      Result := F.StartsWith(Job6b + '.wait.') and F.EndsWith('.exe');
end);
  var PidDelVigia := 0;
  if Length(Vigias) = 1 then
    PidDelVigia := StrToIntDef(PrimerGrupo(Vigias[0], '\.wait\.(\d+)\.exe$'), 0);
  Check('vigia con el pid en el nombre (<job>.wait.<pid>.exe) en la del proyecto, y su .pid en la de los trabajos',
    J['stillRunning'].Si and TFile.Exists(Pidf) and (Length(Vigias) = 1) and
    (PidDelVigia > 0), Dice([Copy(R, 1, 150), Junta(Nombres(Deploy))]));
  // (revisor de baterias, 18-oct-2026) el pid del trabajo, del nombre del vigia: "ha muerto" se mide en el PROCESO, no en el
  // .pid que borra la bateria
  var Pid6b := PidDelVigia;
  Check('kill sin .pid (preparacion): el trabajo vive antes del kill', (Pid6b > 0) and PidVivo(Pid6b),
    Dice([Pid6b, Junta(Vigias)]));
  if TFile.Exists(Pidf) then
  begin
    // lo que hace un deploy fallido antes de rendirse
    Borra(Pidf);
  end;
  R := Principal.Call('delphi_paserver', ['command', 'kill', 'name', PROFILE, 'project', Dproj, 'job', Job6b], 180);
  J := TJson.De(R);
  Check('kill sin .pid: lo mata por el nombre del vigia', J['killed'].Si and
    Es(J['output'].Txt, SK_JOB_TERMINADO_EL_TRABAJO_FMT) and J['output'].Trae(SF_JOB_NOMBRE_DEL_VIGIA), Copy(R, 1, 300));
  var DlLeido := Segundos + 10;
  while (Pid6b <> 0) and PidVivo(Pid6b) and (Segundos < DlLeido) do
    Sleep(200);
  Check('kill sin .pid: el proceso ha muerto de verdad', (Pid6b > 0) and not PidVivo(Pid6b),
    Dice([Pid6b, Junta(Nombres(Deploy))]));
  // 7) sin AllowRemoteRun: remote-run RECHAZADO, install-runner permitido
  R := SrvOff.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj]);
  Check('sin AllowRemoteRun: remote-run rechazado', Rechazado(R) and Es(R, SR_PASERVER_RUN_DISABLED) and
    R.Contains('AllowRemoteRun'), Copy(R, 1, 250));
  R := SrvOff.Call('delphi_paserver', ['command', 'platforms']);
  Check('sin AllowRemoteRun: el resto del tool intacto', TJson.De(R)['platforms'].EsLista, Copy(R, 1, 150));
  Cierra(SrvOff);
  // 8) RemoteRunProjects: lista blanca de proyectos ejecutables. En el modo local la lista llega por el ENTORNO. Aqui se
  // escribia un settings.ini con [Workspace] (sin punto), seccion IGNORADA entera desde la v0.98: el check pasaba por la lista
  // VACIA (fail closed), no por un proyecto que falta en una lista que nombra otros, que es lo que dice (medido 2026-09-26).
  var SrvWl: TCliente := Arranca(Env + ['DELPHI_MCP_REMOTE_RUN_PROJECTS=OtroProyecto'], 120, '', '', 'wl');
  R := SrvWl.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj]);
  Check('proyecto fuera de RemoteRunProjects rechazado', Rechazado(R) and Es(R, SR_REMOTERUN_PROJECT_DENIED_FMT) and
    R.Contains('RemoteRunProjects'), Copy(R, 1, 250));
  R := SrvWl.Call('delphi_workspace', []);
  Check('LibraryZone=1 por defecto: zona anunciada', R.Contains('readableExtra') and Es(R, SN_WS_READONLY_TERRITORY),
    Copy(R, 1, 200));
  Cierra(SrvWl);
  // 9) LibraryZone=0: la lectura se limita a los roots
  var SrvLz: TCliente := Arranca(Env + ['DELPHI_MCP_LIBRARY_ZONE=0'], 120, '', '', 'lz');
  var RTL := RaizDelIde(Principal) + '\source\rtl\sys\System.SysUtils.pas';
  R := SrvLz.Call('delphi_read', ['path', RTL, 'fromline', 1, 'toline', 2]);
  Check('LibraryZone=0: la RTL deja de ser legible', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 200));
  R := SrvLz.Call('delphi_workspace', []);
  Check('LibraryZone=0: se anuncia apagada y sin carpetas', Es(R, SN_WORKSPACE_LIBZONE_OFF) and
    R.Replace(' ', '').Contains('"readableExtra":[]'), Copy(R, 1, 300));
  R := SrvLz.Call('delphi_read', ['path', Script, 'fromline', 1, 'toline', 1]);
  Check('LibraryZone=0: el root sigue legible', not Fallo(R), Copy(R, 1, 200));
  Cierra(SrvLz);
  // 9) un PAServer que no contesta (E0003): DENIED -algo se interpone- y no INTERNAL -el servidor se rompio-, con que mirar
  // (28-sep: tres destinos apagados contestaban INTERNAL, tambien a desktop status)
  var SIN := Scratch + '\_sin_paserver';
  var DeAntes := Trabajos;
  EscribeDos(SIN, 'x');
  try
    R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe',
      'timeoutms', 20000], 180);
  finally
    Borra(SIN);
  end;
  J := TJson.De(R);
  Check('PAServer que no contesta: DENIED y que mirar (era INTERNAL)', Abre(J['error'].Txt, SR_REMOTERUN_PUT_FMT) and
    J['error'].Txt.StartsWith('[RUN-010 DENIED]') and J['error'].Trae('E0003'), Copy(R, 1, 300));
  // ...y el trabajo que no llego a mandarse no queda en la lista de los que este servidor arranco (ROJO en la r13 de la 1.38:
  // jobs lo listaba y su output daba RUN-018 con tres causas que no eran; el completo de Sonnet, 25-dic-2026)
  Check('PAServer que no contesta: el trabajo que no se mando no queda en jobs', DeAntes.Hay and (Trabajos.Txt = DeAntes.Txt),
    Dice([DeAntes.Txt, Trabajos.Txt]));
  // ...y desktop status contra ese destino: no alcanzable es SU respuesta (reachable=false, el motivo en hint, sin error),
  // como en su gemela test-connection (test completo de Opus de la 1.22.0: DENIED)
  EscribeDos(SIN, 'x');
  try
    R := Principal.Call('delphi_desktop', ['command', 'status', 'profile', PROFILE, 'project', Dproj], 180);
  finally
    Borra(SIN);
  end;
  J := TJson.De(R);
  Check('desktop status contra un PAServer que no contesta: reachable=false con el motivo, sin error', J['reachable'].No and
    not J.Trae('error') and J['hint'].Trae('E0003'), Copy(R, 1, 300));
  // desktop type con un salto de linea: salia RUN-026 nombrando un "Argument 3" que el agente nunca mando (revisor del paisaje
  // de la 1.28, J10); en la 1.28 DESK-027 "una linea", y desde la 1.29 el salto viaja codificado y el nodo lo teclea como
  // Intro: pasa la entrada y sigue hasta el nodo (aqui no hay nodo empaquetado: DESK-021, sin teclear nada en ESTA maquina).
  // Lo que no viaja es un NUL: DESK-027, antes de nada
  for var ElTexto in ['uno'#10'dos', 'uno'#13#10'dos'#13] do
  begin
    R := Principal.Call('delphi_desktop', ['command', 'type', 'profile', PROFILE, 'text', ElTexto], 180);
    Check(Format('desktop type con salto %s: no se niega por el salto, llega a buscar el nodo (DESK-021)', [Repr(ElTexto)]),
      Es(R, SR_ADBLINUX_NONODE) and not Es(R, SR_DESKTOP_TYPE_NUL) and not R.Contains('Argument'), Copy(R, 1, 300));
  end;
  R := Principal.Call('delphi_desktop', ['command', 'type', 'profile', PROFILE, 'text', 'uno' + #0 + 'dos'], 180);
  Check('desktop type con un NUL: DESK-027 antes de nada, sin "Argument"', Es(R, SR_DESKTOP_TYPE_NUL) and
    not R.Contains('Argument'), Copy(R, 1, 300));
  // J19 del revisor del paisaje de la 1.28: en un destino Windows una cifra SOLA es su tecla (el nodo la pulsa, VK_0..VK_9) y
  // el servidor la negaba; un numero de dos cifras sigue siendo un codigo de otro sistema. Sin nodo empaquetado aqui: la cifra
  // llega a buscarlo (DESK-021), sin pulsar nada en ESTA maquina
  R := Principal.Call('delphi_desktop', ['command', 'key', 'profile', PROFILE, 'code', '5'], 180);
  Check('J19 key code=5 en Windows: pasa la validacion y llega a buscar el nodo (era DESK needcode)',
    Es(R, SR_ADBLINUX_NONODE) and not Es(R, SR_DESKTOP_NEEDCODE), Copy(R, 1, 300));
  R := Principal.Call('delphi_desktop', ['command', 'key', 'profile', PROFILE, 'code', '28'], 180);
  Check('J19 control: key code=28 en Windows sigue negado (un codigo evdev no es una tecla de Windows)',
    Es(R, SR_DESKTOP_NEEDCODE), Copy(R, 1, 300));
  // R2 del revisor del paisaje de la 1.29: la puerta miraba solo el primer caracter; '+5', '$1B' o '-1' llegaban al nodo, que
  // los leia como codigo virtual (el 5, un boton del raton)
  for var Code in ['+5', '$1B', '-1'] do
  begin
    R := Principal.Call('delphi_desktop', ['command', 'key', 'profile', PROFILE, 'code', Code], 180);
    Check(Format('R2 key code=%s en Windows: negado (no es una cifra sola ni un nombre)', [Code]), Es(R, SR_DESKTOP_NEEDCODE),
      Copy(R, 1, 300));
  end;
  // R5: un texto de solo blancos se teclea como lo demas (se negaba con DESK-002); aqui llega a buscar el nodo
  R := Principal.Call('delphi_desktop', ['command', 'type', 'profile', PROFILE, 'text', '  '], 180);
  Check('R5 type de solo blancos: no se niega por vacio, llega a buscar el nodo (DESK-021)', Es(R, SR_ADBLINUX_NONODE) and
    not Es(R, SR_ADBLINUX_NEEDTEXT), Copy(R, 1, 300));
  // 2ab de la 1.18.2 (revisor, R1): una credencial de SOLO LECTURA no ejecuta. delphi_desktop screenshot/status con project=
  // corre ESE proyecto en el destino (RemoteRun): el revisor lo midio con este montaje - Saluda.exe corrio con --readonly y la
  // respuesta traia su salida. project= no es lectura: READ-002 a la entrada. El control: remote-run de paserver, negado igual
  // con la misma credencial ----
  var SrvRo: TCliente := Arranca(Env + ['--readonly'], 120, '', '', 'ro');
  R := SrvRo.Call('delphi_paserver', ['command', 'remote-run', 'profile', PROFILE, 'project', Dproj]);
  Check('ro: control - remote-run de paserver negado a la entrada (READ-002)', Es(R, SR_READ_ONLY_FMT), Copy(R, 1, 200));
  for var Orden in ['screenshot', 'status', ''] do
  begin
    var Args := Obj(['profile', PROFILE, 'project', Dproj]);
    if Orden <> '' then
      Anade(Args, ['command', Orden]);
    R := SrvRo.Call('delphi_desktop', Args, 180);
    Check(Format('ro: desktop %s con project= NO ejecuta el proyecto: READ-002 a la entrada (2ab, R1)', [IfThen(Orden <> '', Orden,
      'sin command')]), Es(R, SR_READ_ONLY_FMT) and R.Contains('project=') and not R.Contains('nodeOutput'), Copy(R, 1, 250));
  end;
  Cierra(SrvRo);
  // La identidad de remote-run (Fable, revision de la 1.22.2; David: "si, tiene razon Fable"): kill y output solo con un jobId
  // que ESTE servidor emitio para ese perfil y proyecto (valia cualquier id con el alfabeto bueno); exe= solo el binario del
  // proyecto o lo que su .deployproj despliega (valia cualquier fichero de la carpeta del destino); y el deploy por la MISMA
  // lista que remote-run (un homonimo pisaba la carpeta del permitido) ----
  for Cmd in ['kill', 'output'] do
  begin
    R := Principal.Call('delphi_paserver', ['command', Cmd, 'name', PROFILE, 'project', Dproj, 'job', TRABAJO_AJENO], 120);
    Check(Format('ID1 %s con un jobId que este servidor no emitio: RUN-021 (ROJO contra r1222m: valia el alfabeto)', [Cmd]),
      Es(R, SR_REMOTERUN_JOB_AJENO_FMT), Copy(R, 1, 300));
  end;
  // D32 de la 1.29.3: RUN-021 y RUN-001 acaban con los trabajos que SI valen para ese perfil y proyecto, los ultimos cinco del
  // mas antiguo al mas nuevo (tras compactar, Hermes invento un id y lo repitio con kill; antes probo command=jobs y
  // command=list buscando la lista). ROJOS contra el build sin D32: la negativa acababa en "Nothing was stopped or read." ----
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe', 'args',
    Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  var D32Ultimo := TJson.De(R)['jobId'].Txt;
  Check('D32 preparacion: un remote-run de este perfil y proyecto da su jobId', D32Ultimo <> '', Copy(R, 1, 300));
  var D32Ninguno := (TrozosDeFormato(SF_REMOTERUN_NINGUN_TRABAJO)[0]).Trim;
  for Cmd in ['kill', 'output'] do
  begin
    R := Principal.Call('delphi_paserver', ['command', Cmd, 'name', PROFILE, 'project', Dproj, 'job', TRABAJO_AJENO], 120);
    Err := TJson.De(R)['error'];
    var LosIds := D32Ids(Err.Txt);
    Check(Format('D32 %s con un id que no dio: RUN-021 y los que SI valen, como mucho cinco y el ultimo el mas nuevo', [Cmd]),
      Es(Err.Txt, SR_REMOTERUN_JOB_AJENO_FMT) and (LosIds <> nil) and (LosIds[High(LosIds)] = D32Ultimo) and
      (Length(LosIds) <= 5) and Iguales(LosIds, Ordena(LosIds)) and Todos(LosIds, EsSelloUnico) and not MatchStr(TRABAJO_AJENO, LosIds), Copy(Err.Txt, 1, 600));
  end;
  R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PROFILE, 'project', Dproj, 'job', '..\x']);
  Err := TJson.De(R)['error'];
  Check('D32 output con un id mal formado: RUN-001 y la misma lista', Es(Err.Txt, SR_REMOTERUN_BADJOB) and
    ElUltimoDe(Err.Txt, D32Ultimo), Copy(Err.Txt, 1, 600));
  // ...y kill/output SIN job (PAS-002): Hermes, 18-nov, output con out= y kill sin job (la lista la daba solo el primer
  // remote-run)
  for Cmd in ['kill', 'output'] do
  begin
    R := Principal.Call('delphi_paserver', ['command', Cmd, 'name', PROFILE, 'project', Dproj], 120);
    Check(Format('D32 %s sin job: PAS-002 y la misma lista de los que SI valen', [Cmd]), Es(R, SR_PASERVER_JOB_NEEDS_FMT) and
      ElUltimoDe(R, D32Ultimo), Copy(R, 1, 600));
  end;
  // control: el id de ESTE perfil pedido con OTRO perfil del mismo proyecto sigue siendo RUN-021, y la lista de ese otro
  // perfil no lo trae (el mismo dueno que juzga TrabajoNuestro: perfil y proyecto)
  R := Principal.Call('delphi_paserver', ['command', 'output', 'name', PERFIL_LINUX, 'project', Dproj, 'job', D32Ultimo], 120);
  Err := TJson.De(R)['error'];
  Check('D32 control: con otro perfil, RUN-021 y su lista sin el trabajo de este', Es(Err.Txt, SR_REMOTERUN_JOB_AJENO_FMT) and
    not MatchStr(D32Ultimo, D32Ids(Err.Txt)) and ((D32Ids(Err.Txt) <> nil) or Err.Trae(D32Ninguno)), Copy(Err.Txt, 1, 600));
  var SrvD32: TCliente := Arranca(Env, 120, '', '', 'd32');
  R := SrvD32.Call('delphi_paserver', ['command', 'kill', 'name', PROFILE, 'project', Dproj, 'job', D32Ultimo], 120);
  Err := TJson.De(R)['error'];
  Check('D32 un servidor recien arrancado: RUN-021 y que no ha arrancado ninguno (un servidor solo sabe los suyos)',
    Es(Err.Txt, SR_REMOTERUN_JOB_AJENO_FMT) and Err.Trae(D32Ninguno) and (D32Ids(Err.Txt) = nil), Copy(Err.Txt, 1, 600));
  Cierra(SrvD32);
  var Otro := Deploy + '\otro.exe';
  CopiaFichero(APP, Otro);
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', 'otro.exe', 'args',
    Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  Check('ID2 exe= de un nativo de la carpeta que el proyecto no despliega: PAS-063 y nada ejecutado (ROJO: corria)',
    Es(R, SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT) and not R.Contains('hola desde el target'), Copy(R, 1, 300));
  var Odir := Base + '\otro';
  Principal.Call('delphi_create', ['kind', 'project-console', 'name', 'Otro', 'dir', Odir]);
  R := Principal.Call('delphi_build', ['project', Odir + '\Otro.dproj', 'platform', 'Win64', 'target', 'Deploy', 'profile', PROFILE],
    600);
  Check('ID3 deploy de un proyecto que RemoteRunProjects no lista: RUN-007, sin compilar ni desplegar (ROJO: el deploy ' +
      'no miraba la lista)', Es(R, SR_REMOTERUN_PROJECT_DENIED_FMT) and R.Contains('Otro'), Copy(R, 1, 300));
  // D32: la lista de trabajos va DETRAS de la puerta de ejecucion remota; kill sin job de un proyecto que no puede ejecutar
  // recibe la puerta (RUN-007) y ninguna lista (antes de D32, PAS-002: la falta del job iba antes)
  R := Principal.Call('delphi_paserver', ['command', 'kill', 'name', PROFILE, 'project', Odir + '\Otro.dproj'], 120);
  Check('D32 control: kill sin job de un proyecto que no puede ejecutar: la puerta (RUN-007) y sin lista de trabajos',
    Es(R, SR_REMOTERUN_PROJECT_DENIED_FMT) and (D32Ids(R) = nil) and not R.Contains(D32Ninguno), Copy(R, 1, 400));
  // ID4, la pieza de los nombres: las entradas de RemoteRunProjects son RUTAS. Un NOMBRE a secas casaba con cualquier proyecto
  // de ese nombre y un homonimo de otra carpeta desplegaba encima del permitido; ahora no autoriza nada (RUN-022 dice que ruta
  // escribir). La ruta con su .dpr, o sin extension, es el mismo proyecto (el ejemplo del settings lo prometia y la ruta se
  // comparaba exacta). Y el nodo de escritorio sigue por su NOMBRE, que es nuestro: un McpDesktopNode.dproj del agente no pasa
  // por ese permiso ----
  R := Ejecuta_(PROJNAME, Dproj);
  Check('ID4 una entrada a secas con el nombre del proyecto no autoriza: RUN-022 con la ruta a escribir y nada ' +
      'ejecutado (ROJO contra r1222o: el nombre bastaba)', Es(R, SR_REMOTERUN_ENTRADA_A_SECAS_FMT) and
    R.Contains(PROJNAME + '.dproj') and not R.Contains('hola desde el target'), Copy(R, 1, 300));
  var Homo := Base + '\homonimo';
  CreaCarpeta(Homo);
  var Dhomo := Homo + '\' + PROJNAME + '.dproj';
  Escribe(Dhomo, Crlf('<Project/>'));
  R := Ejecuta_(Dproj, Dhomo);
  Check('ID4 un homonimo de otra carpeta, con la lista en la RUTA del permitido: RUN-007 y nada ejecutado',
    Es(R, SR_REMOTERUN_PROJECT_DENIED_FMT) and not R.Contains('hola desde el target'), Copy(R, 1, 300));
  var Filas1: TArray<TArray<string>> := [
    ['su .dpr', Dproj.Substring(0, Length(Dproj) - 6) + '.dpr'],
    ['sin extension', Dproj.Substring(0, Length(Dproj) - 6)]];
  for var Fila in Filas1 do
  begin
    var Etiqueta_ := Fila[0];
    var Entrada := Fila[1];
    R := Ejecuta_(Entrada, Dproj);
    Check(Format('ID4 la ruta del proyecto por %s es el mismo proyecto: pasa la lista y corre (ROJO: se comparaba exacta)',
      [Etiqueta_]), R.Contains('hola desde el target'), Copy(R, 1, 300));
  end;
  var Nodo := Base + '\nodo';
  CreaCarpeta(Nodo);
  var Dnodo := Nodo + '\McpDesktopNode.dproj';
  Escribe(Dnodo, Crlf('<Project/>'));
  R := Ejecuta_('McpDesktopNode', Dnodo);
  Check('ID4 un McpDesktopNode.dproj del agente no pasa por el permiso del nodo: RUN-022 (ROJO: el nombre del nodo ' +
      'autorizaba su homonimo)', Es(R, SR_REMOTERUN_ENTRADA_A_SECAS_FMT), Copy(R, 1, 300));
  // ID5 (quinta ronda de Fable): la lista compara sin extension, y un hermano del .dproj con OTRA (Saluda.txt) casaba con el
  // proyecto permitido; lo que autoriza es un proyecto
  var TXT := Prjdir + '\' + PROJNAME + '.txt';
  Escribe(TXT, Crlf('no soy un proyecto'));
  R := Ejecuta_(Dproj, TXT);
  Check('ID5 un hermano del .dproj con otra extension (Saluda.txt) no pasa por el proyecto: CFG-033 y nada ejecutado ' +
      '(ROJO contra r1222t: casaba sin extension)', Es(R, SR_UNIT_PROJECT_EXT_FMT) and not R.Contains('hola desde el target'),
    Copy(R, 1, 300));
  // ID6 (A8 de la depuracion, R12 de Fable): el perfil tecleado con otras mayusculas sigue con SU nombre, el del .profile del
  // IDE - el que usa el build al desplegar -; seguia con lo tecleado
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE.ToUpper, 'project', Dproj, 'exe', PROJNAME + '.exe',
    'args', Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  J := TJson.De(R);
  Check(Format('ID6 profile=%s tecleado sigue como %s, el nombre del IDE (ROJO contra r1222u: seguia con lo tecleado)',
    [PROFILE.ToUpper, PROFILE]), (J['profile'].Txt = PROFILE) and R.Contains('hola desde el target'), Copy(R, 1, 300));
  // A4 del revisor del paisaje de la 1.27: el nombre del exe= lo juzga EL juez del destino (Lsp.Dproj.MismoNombreEnElDestino),
  // el del sitio del manifiesto. En Linux Tool y tool son dos ficheros: exe=saluda y exe=eco pasaban (SameText/MatchText
  // siempre) y se ejecutaba un fichero que el proyecto no despliega ---- Con el script como argumento: si el juez falla, lo
  // que corre (aqui el gemelo Win64 del lanzador, y NTFS si encuentra Saluda.exe por saluda) acaba solo. Sin el, la roja dejo
  // un python esperando su entrada que tenia la carpeta abierta
  var Filas2: TArray<TArray<string>> := [
    ['saluda', 'el binario del proyecto (Saluda)'],
    ['eco', 'lo que su .deployproj despliega (Eco)']];
  for var Fila in Filas2 do
  begin
    var ExeL := Fila[0];
    var Que := Fila[1];
    R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PERFIL_LINUX, 'project', Dproj, 'exe', ExeL, 'args',
      Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 20000], 180);
    Check(Format('A4 exe=%s en un destino Linux, con otras mayusculas que %s: PAS-063, nada ejecutado (ROJA contra ' +
        'c582da0: pasaba)', [ExeL, Que]), Es(R, SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT), Copy(R, 1, 300));
  end;
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PERFIL_LINUX, 'project', Dproj, 'exe', 'Eco', 'args',
    Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 20000], 180);
  Check('A4 control: exe=Eco, con las mayusculas que despliega, pasa el juez en Linux',
    not Es(R, SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT), Copy(R, 1, 300));
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME.ToLower + '.exe',
    'args', Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  Check(Format('A4 control: en Windows exe=%s es el mismo fichero que %s.exe (como lo compara NTFS): pasa y corre',
    [PROJNAME.ToLower + '.exe', PROJNAME]), R.Contains('hola desde el target'), Copy(R, 1, 300));
  // C1/E1 del revisor del paisaje de la 1.35: el juez de exe= nombraba el binario del proyecto con el nombrador de NUESTROS
  // binarios (BinarioDelDestino: el nombre + .exe o nada), mientras el exe por defecto usa EL del proyecto (NombreDelBinario,
  // con su OutputExt; J18 de la 1.28 arreglo solo ese lado). Con OutputExt=bin en Linux64 el binario es Saluda.bin: exe=Saluda
  // pasaba (no se despliega) y exe=Saluda.bin se negaba (es el suyo) ----
  Escribe(Dproj, Crlf('''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup><OutputExt>bin</OutputExt></PropertyGroup>
    </Project>

    '''));
  try
    var R1 := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PERFIL_LINUX, 'project', Dproj, 'exe', PROJNAME,
      'args', Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 20000], 180);
    var R2 := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PERFIL_LINUX, 'project', Dproj, 'exe', PROJNAME +
      '.bin', 'args', Format('"%s"', [Script.Replace(#92, '/')]), 'timeoutms', 20000], 180);
    Check(Format('C1 con OutputExt=bin en Linux64, exe=%s (no es su binario ni se despliega): PAS-063; exe=%s.bin (su ' +
        'binario): pasa el juez (ROJA contra 78a0b9d2: al reves)', [PROJNAME, PROJNAME]),
      Es(R1, SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT) and NoEs(R2, SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT),
      Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  finally
    Escribe(Dproj, Crlf('<Project/>'));
  end;
  // D14 de la 1.29.3 (A6): en un destino Linux o macOS, un codigo de 129 a 192 es como el lanzador da un programa muerto por
  // una senal (128 + su numero, McpRunJob: Codigo := JOB_RC_SENAL_BASE + (Estado and $7F), NodeProtocolo.inc); el 139 solo no
  // lo decia (Hermes, 17-nov, con la salida cortada). Aqui el destino "Linux" es el gemelo Win64 del lanzador con un programa
  // que SALE con 139: la nota lo dice con su "a no ser que el programa lo devolviera el mismo" ----
  var ECO := Deploy + '\Eco';
  if not Existe(ECO) then
    CopiaFichero(APP, ECO);
  var SIG := Deploy + '\sale139.py';
  Escribe(SIG, Crlf('''
    import sys
    print("antes de la senal", flush=True)
    sys.exit(139)

    '''));
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PERFIL_LINUX, 'project', Dproj, 'exe', 'Eco', 'args',
    Format('"%s"', [SIG.Replace(#92, '/')]), 'timeoutms', 20000], 180);
  J := TJson.De(R);
  Check('A6 destino Linux, exitCode 139: signalNote RUN-036 con la senal 11 (ROJO sin A6: el codigo solo)',
    (J['exitCode'].Num = 139) and Es(J['signalNote'].Txt, SN_REMOTERUN_SENAL_FMT) and
    J['signalNote'].Trae('signal 11'), Copy(R, 1, 400));
  R := Principal.Call('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'exe', PROJNAME + '.exe', 'args',
    Format('"%s"', [SIG.Replace(#92, '/')]), 'timeoutms', 30000], 180);
  J := TJson.De(R);
  Check('A6 control: el mismo 139 en un destino Windows no lleva signalNote (alli es el codigo del programa)',
    (J['exitCode'].Num = 139) and not J.Trae('signalNote'), Copy(R, 1, 400));
end;

initialization
  Apunta('remoterun', 'remote-run', TRemoterun);

end.
