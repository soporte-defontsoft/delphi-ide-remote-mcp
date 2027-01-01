unit Bat.DesktopSalida1231;

{ V99 de la 1.23.1: el recorte de lo que ve el agente no es del proceso interno.

  V80 (1.23.1) puso UNA cola de salida (400 lineas, 64K) a lo que remote-run
  devuelve al agente, y la puso DENTRO de Lsp.RemoteRun.RemoteRun. Pero
  delphi_desktop llama a ese mismo RemoteRun para correr el nodo y lee de su
  salida el PROTOCOLO (CAPTURE=, la lista de ventanas, WINERR=): con un escritorio
  de muchas ventanas la linea CAPTURE= - que va DELANTE de la lista - se caia de
  la cola, y status decia reachable=false con la captura hecha. Hallado por la
  pasada del paisaje del diff (27-oct). Ahora el nodo recibe su salida entera y
  la cola es solo de lo que se le da al agente.

  Sin PAServer: el paclient falso de test_remoterun (tests/python/paclient_stub.py) corre
  el lanzador real sobre un "nodo" de mentira: un programa de consola que esta
  bateria compila y que imprime el protocolo del nodo - CAPTURE= y 450 ventanas -
  diga lo que diga su linea de ordenes (el nodo de verdad recibe su clave delante).

    D1 status con CAPTURE= y 450 ventanas detras: reachable=true (ROJO contra
       el build con la cola dentro de RemoteRun: la captura se caia)
    C1 control: remote-run del MISMO programa al agente sigue recortado
       (outputTruncated, la cola de V80)

  De tests\python\test_desktop_salida_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba;

const
  PROFILE = 'perfil';
  NOMBRE = 'Ventanas';
  VENTANAS = 450;

type
  TDesktopSalida1231 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TDesktopSalida1231.Mide;
begin
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  var Prjdir := Base + '\proj';
  var Dproj := Prjdir + '\' + NOMBRE + '.dproj';
  // fuera de la jaula (1.27)
  var Stub := PaclientFalso;
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS='];
  Env := Env + ['DELPHI_MCP_ROOTS=' + Base];
  Env := Env + ['DELPHI_MCP_PACLIENT=' + Stub];
  Env := Env + ['MCP_STUB_SCRATCH=' + Scratch];
  Env := Env + ['MCP_STUB_RUNJOB_EXE=' + RunjobEXE];
  Env := Env + ['DELPHI_MCP_ALLOW_REMOTE_RUN=1'];
  Env := Env + ['DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Dproj];
  Env := Env + ['DELPHI_MCP_DESKTOP_HOSTS=*'];
  var Ad := AppdataPerfil(Base, PROFILE, '127.0.0.1');
  var Host := '127.0.0.1';
  Env := Env + ['APPDATA=' + Ad];
  Env := Env + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  Arranca(Env, 300);
  // el "nodo": imprime el protocolo y sale, sin mirar sus argumentos
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
  Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
  var Dpr := Prjdir + '\' + NOMBRE + '.dpr';
  Escribe(Dpr, Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'var'#10'  I: Integer;'#10'begin'#10'  ' +
      'Writeln(''CAPTURE=/tmp/captura.png'');'#10'  Writeln(''  %d visible windows:'');'#10'  for I := 1 to %d do'#10'  ' +
      '  Writeln(''  WINDOW 0 0 10 10 Ventana '', I);'#10'end.'#10, [NOMBRE, VENTANAS, VENTANAS])));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
  var Salida := B['output'];
  Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
    Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
  var Deploy := Scratch + '\' + NOMBRE;
  CreaCarpeta(Deploy);
  CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
  R := Llama('delphi_desktop', ['command', 'status', 'profile', PROFILE, 'project', Dproj], 180);
  var J := TJson.De(R);
  Check(Format('D1 status con CAPTURE= y %d ventanas detras: reachable=true (ROJO contra la cola dentro de RemoteRun)',
    [VENTANAS]), J['reachable'].Si, Copy(R, 1, 400));
  R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROFILE, 'project', Dproj, 'timeoutms', 30000], 180);
  J := TJson.De(R);
  Check('C1 control: remote-run del mismo programa al agente sigue recortado (outputTruncated, V80)',
    J['outputTruncated'].Si and not J['output'].Trae('CAPTURE='), Copy(R, 1, 300));
end;

initialization
  Apunta('desktop_salida_1231', 'desktop: el nodo lee su salida entera 1.23.1 (V99)', TDesktopSalida1231);

end.
