unit Bat.DesktopRan1291;

{ ran=false de delphi_desktop dice por que (dirigido final de Hermes de la 1.29.1, 11-nov-2026).

  Tras reiniciar el Fedora, una captura de Hermes llego perfecta con "ran": false y nada mas: delphi_desktop copiaba el
  success del remote-run que corre el nodo y no su exitCode ni su stillRunning, asi que el agente no sabia si el nodo
  habia fallado, si seguia vivo o si la captura valia.

  Sin PAServer: el paclient falso (tests/python/paclient_stub.py) corre el lanzador real sobre un "nodo" de mentira que esta
  bateria compila, como test_desktop_salida_1231: imprime CAPTURE= y despues sale con el codigo que le pide su fichero
  de modo, o se queda vivo pasado el plazo de la llamada (apunta su PID, y la bateria lo mata por ese PID).

    R0 control: un nodo que sale con 0 da ran=true y ni exitCode ni ranNote
    R1 un nodo que sale con 3 tras capturar: ran=false, exitCode 3 y DESK-028; reachable sigue true
       (ROJO contra 39ba35a4: ran=false a secas)
    R2 un nodo que sigue vivo al plazo: ran=false, stillRunning y DESK-029 con los segundos del plazo
       (ROJO contra 39ba35a4)

  De tests\python\test_desktop_ran_1291.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Maquina, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PROFILE = 'perfil';
  NOMBRE = 'NodoRan';

type
  TDesktopRan1291 = class(TPrueba)
  strict private
    Dproj: string;
    Modo: string;
    function Estado(const ModoLeido: string): TJson;
  public
    procedure Mide; override;
  end;

function TDesktopRan1291.Estado(const ModoLeido: string): TJson;
begin
  EscribeDos(Modo, ModoLeido);
  Result := TJson.De(Llama('delphi_desktop', ['command', 'status', 'profile', PROFILE, 'project', Dproj], 240));
end;

procedure TDesktopRan1291.Mide;
begin
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  var Prjdir := Base + '\proj';
  Dproj := Prjdir + '\' + NOMBRE + '.dproj';
  var Deploy := Scratch + '\' + NOMBRE;
  // lo que hace el nodo: un codigo de salida, o "vive"
  Modo := Deploy + '\modo.txt';
  // el PID del nodo que se queda vivo, para matarlo por el
  var Pidf := Deploy + '\pid.txt';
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
  var Vivo := 0;
  try
    var R := Llama('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
    Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
    Escribe(Prjdir + '\' + NOMBRE + '.dpr', Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  ' +
        'Winapi.Windows, System.SysUtils, System.IOUtils;'#10#10'var'#10'  Modo: string;'#10'begin'#10'  ' +
        'Writeln(''CAPTURE=/tmp/captura.png'');'#10'  Modo := Trim(TFile.ReadAllText(''modo.txt''));'#10'  if Modo = ' +
        '''vive'' then'#10'  begin'#10'    TFile.WriteAllText(''pid.txt'', IntToStr(GetCurrentProcessId));'#10'    ' +
        'Sleep(180000);'#10'  end'#10'  else'#10'    Halt(StrToIntDef(Modo, 0));'#10'end.'#10, [NOMBRE])));
    var B := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
    var Salida := B['output'];
    Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
      Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
    CreaCarpeta(Deploy);
    CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
    var J := Estado('0');
    Check('R0 control: un nodo que sale con 0 da ran=true, sin exitCode ni ranNote', J['ran'].Si and
      not J.Trae('exitCode') and not J.Trae('ranNote') and J['reachable'].Si, J.Txt);
    J := Estado('3');
    Check('R1 un nodo que sale con 3 tras capturar: ran=false, exitCode 3 y DESK-028 (ROJO: ran=false a secas)',
      J['ran'].No and (J['exitCode'].Num = 3) and Abre(J['ranNote'].Txt, SN_DESKTOP_NODO_CODIGO_FMT) and
      J['ranNote'].Trae('3'), J.Txt);
    Check('R1b ...y la captura que hizo cuenta: reachable sigue true, sin error', J['reachable'].Si and not J.Trae('error'),
      J.Txt);
    // el paclient falso vuelve en 1 s con el nodo vivo (como O3 de test_remoterun_out_1291); el servidor espera su plazo
    // entero (60 s) y lo da por vivo
    EscribeDos(Scratch + '\_espera', '1');
    J := Estado('vive');
    Borra(Scratch + '\_espera');
    if TFile.Exists(Pidf) then
      Vivo := StrToInt(Texto(Pidf).Trim)
    else
      Vivo := 0;
    Check('R2 un nodo vivo al plazo: ran=false, stillRunning y DESK-029 con los 60 s (ROJO: ran=false a secas)',
      J['ran'].No and J['stillRunning'].Si and Abre(J['ranNote'].Txt, SN_DESKTOP_NODO_SIGUE_FMT) and J['ranNote'].Trae('60'),
      J.Txt);
  finally
    if (Vivo <> 0) and PidVivo(Vivo) then
    begin
      try
        MataAlHijo(Vivo);
      except
      end;
      Sleep(1000);
    end;
    Cierra(Srv);
  end;
  Check('el nodo vivo de R2 acabo muerto (por su PID)', not ((Vivo <> 0) and PidVivo(Vivo)), IntToStr(Vivo));
end;

initialization
  Apunta('desktop_ran_1291', 'desktop: ran=false dice por que (1.29.1)', TDesktopRan1291);

end.
