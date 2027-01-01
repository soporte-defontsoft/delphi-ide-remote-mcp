unit Bat.Tray;

{ E2E battery for the TRAY host (/gui) - the mode nobody had ever tested.

  Las 51 baterias que existian arrancan el exe en modo TERMINAL: 36 por stdio y
  13 con --http. El modo bandeja, que es EL QUE CORRE EN PRODUCCION, tenia cero.
  Eso significa que las tres diferencias reales del host de bandeja no las
  cubria nadie:

    - hace FreeConsole al arrancar: cualquier cosa que escriba en la consola
      despues de eso levanta un error de E/S en un proceso que ya no la tiene
    - corre dentro de un bucle de mensajes VCL, no en un main lineal
    - coge el puerto de settings.ini y solo de ahi (RunTray ignora la linea de
      comandos: CreateHttpServer(0))

    T1  la bandeja levanta el HTTP que dice settings.ini, sin puerto en la
        linea de comandos, y contesta initialize
    T2  el bloque "server" dice la verdad sobre quien contesta: modo bandeja,
        transporte http, y el pid es el del proceso que hemos lanzado
    T3  NO HAY DERIVA entre hosts: el mismo exe con el mismo settings.ini
        sirve exactamente las mismas tools en bandeja y en terminal. El .dpr
        lo promete ("one project cannot drift"); esto lo mide
    T4  FreeConsole no rompe ninguna tool: una tanda representativa contesta,
        incluida una que arranca un hijo DelphiLSP
    T5  cerrar la bandeja A LO BRUTO (taskkill /F, que es como se cierra de
        verdad) no deja hijos DelphiLSP huerfanos
    T6  el host de SERVICIO, en lo unico que se deja medir sin el SCM: el
        proceso SE VA cuando el despachador de servicios vuelve. En produccion
        se quedaba 30 s tras cada parada, hasta que el SCM lo mataba
    T7  una segunda copia con el mismo puerto lo dice en un cuadro y se
        cierra sola; la primera sigue atendiendo

  De tests\python\test_tray.py. }

interface

implementation

uses
  Winapi.Windows, System.JSON, Bat.Maquina, Bat.Handles, System.SysUtils, Bat.Arnes, Bat.Prueba;

const
  TOK = 'tray-bat';

type
  TTray = class(TPrueba)
  strict private
    function Contesta(const AMensaje: string): Boolean;
    function SinElScm(out AErrores: string): Integer;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TTray.SitioDelExe: string;
begin
  Result := '';
end;

{ Una respuesta de tools/call que es un EXITO: con texto y sin isError. }
function TTray.Contesta(const AMensaje: string): Boolean;
begin
  var M := TJson.De(AMensaje);
  Result := M['result'].Hay and not M['error'].Algo and not M['result']['isError'].Si and (TextoDe(M) <> '');
end;

{ El host de servicio lanzado a mano: su codigo (-1, seguia vivo a los 20 s y se le mato), y lo que escribe por su salida de errores. }
function TTray.SinElScm(out AErrores: string): Integer;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Sec: TSecurityAttributes;
  Codigo: DWORD;
begin
  var Fichero := Base + '\errores.txt';
  Sec.nLength := SizeOf(Sec);
  Sec.lpSecurityDescriptor := nil;
  Sec.bInheritHandle := True;
  var Err := CreateFile(PChar(Fichero), GENERIC_WRITE, FILE_SHARE_READ, @Sec, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  var Nada := CreateFile('NUL', GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sec, OPEN_EXISTING, 0, 0);
  try
    SI := Default(TStartupInfo);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES;
    SI.hStdInput := Nada;
    SI.hStdOutput := Nada;
    SI.hStdError := Err;
    var Orden: string := '"' + Exe + '" --service';
    UniqueString(Orden);
    Win32Check(CreateProcess(nil, PChar(Orden), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(Base), SI, PI));
    CloseHandle(PI.hThread);
    if WaitForSingleObject(PI.hProcess, 20000) = WAIT_OBJECT_0 then
    begin
      GetExitCodeProcess(PI.hProcess, Codigo);
      Result := Codigo;
    end
    else
    begin
      MataAlHijo(PI.dwProcessId);
      Result := -1;
    end;
    CloseHandle(PI.hProcess);
  finally
    CloseHandle(Nada);
    CloseHandle(Err);
  end;
  AErrores := Crudo(Fichero);
end;

procedure TTray.Mide;
var
  Errores: string;
begin
  // Git tiene su propia jaula completa; .git comun de un worktree queda fuera.
  var GitRepo := Base + '\git-fixture';
  Haz(['git', 'init', '-b', 'main', GitRepo]);
  var PortGui := PuertoLibre;
  var PortTerm := PuertoLibre;
  EscribeDos(Base + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Bandeja]'#10'Token=%s'#10 +
    'Roots=%s'#10, [PortGui, TOK, Base]));
  // las dos bandejas, en un escritorio aparte: ni su icono ni su cuadro salen en el de quien corre la bateria (David, 30-dic-2026: dos
  // iconos iguales en su maquina, y habia que saber de quien era cada uno)
  var Aparte := TEscritorioAparte.Create('mcp-bateria-tray');
  var Gui := TPrograma.Create('"' + Exe + '" /gui', Base, nil, Aparte.Nombre);
  try
    // el terminal, por EL lanzador del arnes: al final se PARA
    ArrancaHttp(PortTerm);
    // T1: el host de bandeja levanta VCL antes que el HTTP: tarda mas que el terminal. Se espera al PUERTO, no a un sleep a ojo
    var Arriba := LevantaElPuerto(Gui, PortGui);
    Check(Format('T1 la bandeja levanta el puerto de settings.ini (%d)', [PortGui]), Arriba, 'no escucha en 40s');
    if Arriba then
    begin
      Sleep(200);
      var Cg: TCliente := Cliente(PortGui, TOK, 120, 'tray-bat');
      Check('T1b initialize contesta', TJson.De(Cg.Inicio)['result']['serverInfo'].Algo, Copy(Cg.Inicio, 1, 300));
      // T2
      var Donde := TJson.De(Cg.Call('delphi_workspace', []))['server'];
      Check('T2 el bloque server dice modo bandeja (tray)', Donde['mode'].Txt = 'tray', Donde['mode'].Txt);
      Check('T2b dice transporte http', Donde['transport'].Txt = 'http', Donde['transport'].Txt);
      Check(Format('T2c el pid es el proceso que hemos lanzado (%d)', [Gui.Pid]), Donde['pid'].Num = Gui.Pid, Donde['pid'].Txt);
      // T3
      var Na := ToolsDe(Cg);
      var Nb := ToolsDe(Cliente(PortTerm, TOK, 120, 'tray-bat'));
      Check(Format('T3 bandeja y terminal sirven las MISMAS tools (%d)', [Length(Na)]), (Na <> nil) and Iguales(Ordena(Na), Ordena(Nb)),
        Format('solo bandeja: %s | solo terminal: %s', [Junta(Menos(Na, Nb)), Junta(Menos(Nb, Na))]));
      // T4: sin consola (FreeConsole), cualquier escritura a Output seria un error de E/S. Se ejercitan tools de distinta
      // naturaleza, la ultima de las que levantan el motor LSP
      // el motor necesita un proyecto para tener algo que decir: el suyo (era el repo, que donde corra puede no estar)
      var Suyo := Base + '\proyecto';
      Cg.Call('delphi_create', ['kind', 'project-console', 'name', 'Bandeja', 'dir', Suyo]);
      Cg.Call('delphi_create', ['kind', 'unit', 'name', 'UBandeja', 'project', Suyo + '\Bandeja.dproj']);
      var Unidad := Suyo + '\UBandeja.pas';
      var Llamadas: TArray<TArray<string>> := [['delphi_help', 'command', 'tasks'], ['delphi_list', 'root', Suyo],
        ['delphi_read', 'path', Unidad, 'fromline', '1', 'toline', '20'], ['delphi_search', 'root', Suyo, 'query', 'UBandeja'],
        ['delphi_git', 'repo', GitRepo, 'command', 'status'], ['delphi_symbols', 'path', Unidad], ['delphi_diagnostics', 'path', Unidad]];
      for var L in Llamadas do
      begin
        var A := TJSONObject.Create;
        for var I := 0 to (Length(L) - 1) div 2 - 1 do
          A.AddPair(L[1 + 2 * I], L[2 + 2 * I]);
        var R := Cg.Entera('tools/call', Obj(['name', L[0], 'arguments', A]), 180);
        if L[0] = 'delphi_diagnostics' then
          Check('T4b delphi_diagnostics (motor LSP) contesta en bandeja', Contesta(R), Copy(R, 1, 160))
        else
          Check(Format('T4 %s contesta sin consola (%d bytes)', [L[0], Length(TextoDe(TJson.De(R)))]), Contesta(R), Copy(R, 1, 120));
      end;
      // T7: una segunda copia con el mismo puerto se quedaba en la bandeja sin atender a nadie, con el motivo en el globo del icono
      var Segunda := Base + '\segunda';
      var Exe2 := CopiaExe(Segunda, []);
      CopiaFichero(Base + '\settings.ini', Segunda + '\settings.ini');
      var Otra := TPrograma.Create('"' + Exe2 + '" /gui', Segunda, nil, Aparte.Nombre);
      try
        var Dicho := Aparte.Cuadro(Otra.Pid, 30);
        Check(Format('T7 la segunda copia con el mismo puerto (%d) lo dice en un cuadro, con el puerto y lo que hace. ROJO contra 1.40.0: ' +
          'se quedaba callada en la bandeja', [PortGui]), Dicho.Contains(PortGui.ToString) and Dicho.Contains('This copy closes now.'),
          if Dicho <> '' then Copy(Dicho, 1, 300) else 'ningun cuadro en 30 s');
        var Rc2 := Otra.Espera(20);
        Check('T7b ...y al cerrarlo se va sola, con codigo 1. ROJO contra 1.40.0', Rc2 = 1, Format('rc=%d (-1 = sigue viva)', [Rc2]));
      finally
        Otra.Free;
      end;
      Check('T7c la primera sigue atendiendo', Contesta(Cg.Entera('tools/call', Obj(['name', 'delphi_workspace', 'arguments', Obj([])]), 60)));
      // T5
      var Hijos := HijosDe(Gui.Pid, 'DelphiLSP.exe');
      Check(Format('T5 la bandeja tiene hijos DelphiLSP que perder (%d)', [Length(Hijos)]), Hijos <> nil, 'ninguno: T5b no estaria midiendo nada');
      // a lo bruto, que es lo que se mide; sus atomos se recogen
      MataAlHijo(Gui.Pid);
      // se ESPERA a que se vayan (hasta 15 s), no un sleep de 3 a ojo
      var Vivos: TArray<Integer> := nil;
      for var N := 1 to 15 do
      begin
        Vivos := nil;
        for var H in Hijos do
          if PidVivo(H) then
            Vivos := Vivos + [H];
        if Vivos = nil then
          Break;
        Sleep(1000);
      end;
      Check('T5b cerrada a lo bruto no deja DelphiLSP huerfanos', Vivos = nil, 'siguen vivos: ' + Pids(Vivos));
    end;
  finally
    if Gui.Vivo then
      MataAlHijo(Gui.Pid);
    Gui.Free;
    Aparte.Free;
  end;
  // T6: lanzado a mano, el despachador de servicios falla al instante (no lo lanzo el SCM); el hilo de arranque manda entonces WM_QUIT a
  // la ventana de la aplicacion de la VCL y el hilo principal tiene que salir de su bucle. El exe es de consola y esa aplicacion NO
  // TENIA ventana: el WM_QUIT iba a la cola de quien lo mandaba, el principal no salia nunca, y en produccion el proceso seguia 30 s
  // tras cada parada, hasta que el SCM lo mataba (medido el 30-sep-2026). El tope, por DEBAJO de esos 30 s. Y un TESTIGO de que corrio
  // la rama de servicio: no escribe nada en stderr (si --service dejase de reconocerse, el modo terminal veria el fin de su entrada y
  // saldria tambien con 0, pero habiendo escrito su arranque ahi)
  var T0 := Segundos;
  var Rc := SinElScm(Errores);
  Check(Format('T6 el host de servicio lanzado sin el SCM se va SOLO (%.1f s): su bucle principal acaba cuando el despachador de servicios ' +
    'vuelve', [Segundos - T0]), (Rc = 0) and (Errores = ''), Format('rc=%d (-1 = seguia vivo a los 20 s y se le mato), stderr=%s', [Rc,
    Copy(Errores, 1, 160)]));
end;

initialization
  Apunta('tray', 'test_tray', TTray);

end.
