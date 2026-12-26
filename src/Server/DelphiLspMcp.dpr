program DelphiLspMcp;

{ DelphiLSP MCP Service - ONE project, one executable, three ways to run it.

    (no switch)      TERMINAL. MCP over stdio, for a local client that spawns
                     this process. Add --http [port] for Streamable HTTP - the
                     REMOTE mode: this Windows machine (with RAD Studio) serves
                     agents running anywhere, Linux included.
    /service         WINDOWS SERVICE (what the SCM launches - the switch is
                     baked into the registered ImagePath at install time).
                     Install and remove it with:
                         DelphiLspMcp.exe /install     (elevated)
                         DelphiLspMcp.exe /uninstall   (elevated)
    /gui             TRAY APP. Starts iconized; double-click for the live log.

  Extra switches, any mode:
    --readonly       Whole process read-only, whatever the transport: mutating
                     tools (edit/create/build/run/package and git write
                     commands) are refused.

  Credentials and the workspace jail come from settings.ini next to the exe or
  from the environment - see settings.example.ini.

  WHY ONE PROJECT: the three hosts must expose exactly the same tools, and a
  tool is only registered if its unit is LINKED. Two projects meant two uses
  clauses to keep in sync by hand, and a unit added to one and forgotten in the
  other silently gave that host fewer tools. One project cannot drift. The
  wiring they share (managers, the single gate, its outbound filter, the vault)
  lives in Lsp.Host - never copied per host.

  WHY the console apptype below, even though two of the three modes have no
  console: the stdio transport reads and writes the Pascal Input/Output text
  files, and the RTL only binds those in a console application. The tray mode
  releases the console at startup instead; a service never gets one.

  Logging goes to logs\ next to the exe in every mode (Lsp.LogSink, started
  by TMcpHost) and in terminal mode to stderr as well; stdout carries only
  protocol messages (stdio mode).
  MCP plumbing: vendored gdksoftware/delphi-mcp-server (MIT), see vendor/. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.SyncObjs,
  System.StrUtils,
  System.JSON,
  Winapi.Windows,
  Vcl.Forms,
  Vcl.SvcMgr,
  MCPServer.Types in '..\..\vendor\src\Protocol\MCPServer.Types.pas',
  MCPServer.Serializer in '..\..\vendor\src\Protocol\MCPServer.Serializer.pas',
  MCPServer.Schema.Generator in '..\..\vendor\src\Protocol\MCPServer.Schema.Generator.pas',
  MCPServer.JsonRpcProcessor in '..\..\vendor\src\Protocol\MCPServer.JsonRpcProcessor.pas',
  MCPServer.Logger in '..\..\vendor\src\Core\MCPServer.Logger.pas',
  MCPServer.Settings in '..\..\vendor\src\Core\MCPServer.Settings.pas',
  MCPServer.Registration in '..\..\vendor\src\Core\MCPServer.Registration.pas',
  MCPServer.ManagerRegistry in '..\..\vendor\src\Core\MCPServer.ManagerRegistry.pas',
  MCPServer.Tool.Base in '..\..\vendor\src\Tools\MCPServer.Tool.Base.pas',
  MCPServer.Resource.Base in '..\..\vendor\src\Resources\MCPServer.Resource.Base.pas',
  MCPServer.Resource.Server in '..\..\vendor\src\Resources\MCPServer.Resource.Server.pas',
  MCPServer.StdioTransport in '..\..\vendor\src\Server\MCPServer.StdioTransport.pas',
  MCPServer.IdHTTPServer in '..\..\vendor\src\Server\MCPServer.IdHTTPServer.pas',
  MCPServer.CoreManager in '..\..\vendor\src\Managers\MCPServer.CoreManager.pas',
  MCPServer.ToolsManager in '..\..\vendor\src\Managers\MCPServer.ToolsManager.pas',
  MCPServer.ResourcesManager in '..\..\vendor\src\Managers\MCPServer.ResourcesManager.pas',
  // ONE list now: every mode links the same units, so no host can expose
  // fewer tools than another (that drift is why the two projects merged).
  Lsp.Texts in 'Lsp.Texts.pas',
  Lsp.Transport.Process in 'Lsp.Transport.Process.pas',
  Lsp.Client in 'Lsp.Client.pas',
  Lsp.Discovery in 'Lsp.Discovery.pas',
  Lsp.Guard in 'Lsp.Guard.pas',
  Lsp.Dproj in 'Lsp.Dproj.pas',
  Lsp.ConfigFabricator in 'Lsp.ConfigFabricator.pas',
  Lsp.Session in 'Lsp.Session.pas',
  Lsp.References in 'Lsp.References.pas',
  Lsp.Sandbox in 'Lsp.Sandbox.pas',
  Lsp.ProcessLaunch in 'Lsp.ProcessLaunch.pas',
  Lsp.BuildRunner in 'Lsp.BuildRunner.pas',
  Lsp.Patch in 'Lsp.Patch.pas',
  Lsp.TextEdit in 'Lsp.TextEdit.pas',
  Mcp.Tools.DelphiLsp in 'Mcp.Tools.DelphiLsp.pas',
  Mcp.Tools.DelphiExtra in 'Mcp.Tools.DelphiExtra.pas',
  Mcp.Tools.Config in 'Mcp.Tools.Config.pas',
  Mcp.Tools.PAServer in 'Mcp.Tools.PAServer.pas',
  Mcp.Tools.Adb in 'Mcp.Tools.Adb.pas',
  Mcp.Tools.Desktop in 'Mcp.Tools.Desktop.pas',
  Mcp.Tools.Components in 'Mcp.Tools.Components.pas',
  Mcp.Tools.FileOps in 'Mcp.Tools.FileOps.pas',
  Mcp.Tools.DelphiPatch in 'Mcp.Tools.DelphiPatch.pas',
  Mcp.Tools.TextEdit in 'Mcp.Tools.TextEdit.pas',
  Mcp.Tools.Workspace in 'Mcp.Tools.Workspace.pas',
  Mcp.Tools.Report in 'Mcp.Tools.Report.pas',
  Mcp.Vault.Seed in 'Mcp.Vault.Seed.pas',
  Mcp.Vault.Session in 'Mcp.Vault.Session.pas',
  Mcp.Tools.Vault in 'Mcp.Tools.Vault.pas',
  Lsp.Scaffold in 'Lsp.Scaffold.pas',
  Mcp.Tools.Scaffold in 'Mcp.Tools.Scaffold.pas',
  Lsp.Host in 'Lsp.Host.pas',
  Lsp.Files in 'Lsp.Files.pas',
  Lsp.ShaCache in 'Lsp.ShaCache.pas',
  Lsp.ProjectUnits in 'Lsp.ProjectUnits.pas',
  Lsp.Styles in 'Lsp.Styles.pas',
  Mcp.Tools.Styles in 'Mcp.Tools.Styles.pas',
  Mcp.Tools.Messages in 'Mcp.Tools.Messages.pas',
  Mcp.Tools.Changeset in 'Mcp.Tools.Changeset.pas',
  Mcp.Tools.Designer in 'Mcp.Tools.Designer.pas',
  Mcp.Tools.Rename in 'Mcp.Tools.Rename.pas',
  Mcp.Tools.Test in 'Mcp.Tools.Test.pas',
  Mcp.Tools.Help in 'Mcp.Tools.Help.pas',
  Lsp.TestRunner in 'Lsp.TestRunner.pas',
  Lsp.Rename in 'Lsp.Rename.pas',
  Lsp.Changeset in 'Lsp.Changeset.pas',
  Lsp.Service in 'Lsp.Service.pas',
  UTrayMain in 'UTrayMain.pas' {FormTray},
  Lsp.Attributes in 'Lsp.Attributes.pas',
  Lsp.Imagen in 'Lsp.Imagen.pas',
  Lsp.PackageMap in 'Lsp.PackageMap.pas',
  Lsp.DesignerBin in 'Lsp.DesignerBin.pas',
  Lsp.DesignerBinding in 'Lsp.DesignerBinding.pas',
  Lsp.Base64 in 'Lsp.Base64.pas',
  Lsp.InlineImages in 'Lsp.InlineImages.pas',
  Lsp.LogSink in 'Lsp.LogSink.pas',
  Lsp.ErrorMode in 'Lsp.ErrorMode.pas',
  Lsp.NetDrives in 'Lsp.NetDrives.pas',
  Lsp.Chm in 'Lsp.Chm.pas',
  Lsp.Docs in 'Lsp.Docs.pas',
  Mcp.Tools.Docs in 'Mcp.Tools.Docs.pas',
  Lsp.Pascal in 'Lsp.Pascal.pas',
  Lsp.Preproceso in 'Lsp.Preproceso.pas',
  Lsp.PascalDecl in 'Lsp.PascalDecl.pas',
  Lsp.DesignerMetaGen in 'Lsp.DesignerMetaGen.pas',
  Lsp.Regex in 'Lsp.Regex.pas',
  Lsp.Json in 'Lsp.Json.pas',
  Lsp.Listas in 'Lsp.Listas.pas',
  Lsp.FormRender in 'Lsp.FormRender.pas',
  Lsp.DesignerEdit in 'Lsp.DesignerEdit.pas',
  Lsp.DesignerForma in 'Lsp.DesignerForma.pas',
  Lsp.Rutas in 'Lsp.Rutas.pas',
  Lsp.Casa in 'Lsp.Casa.pas',
  Lsp.Settings in 'Lsp.Settings.pas',
  Lsp.Identidad in 'Lsp.Identidad.pas',
  Lsp.TodoONada in 'Lsp.TodoONada.pas',
  Lsp.Args in 'Lsp.Args.pas',
  Lsp.Codificacion in 'Lsp.Codificacion.pas',
  Mcp.Tools.Git in 'Mcp.Tools.Git.pas',
  Lsp.Lugares in 'Lsp.Lugares.pas',
  Lsp.Mascara in 'Lsp.Mascara.pas',
  Lsp.Png in 'Lsp.Png.pas',
  Lsp.Herencia in 'Lsp.Herencia.pas',
  Lsp.AtomosRtl in 'Lsp.AtomosRtl.pas',
  Lsp.Reparse in 'Lsp.Reparse.pas',
  Lsp.TextoDelNodo in 'Lsp.TextoDelNodo.pas',
  Lsp.Lineas in 'Lsp.Lineas.pas',
  Lsp.Extensiones in 'Lsp.Extensiones.pas',
  Lsp.RegistroDelIde in 'Lsp.RegistroDelIde.pas',
  Lsp.Papelera in 'Lsp.Papelera.pas',
  Lsp.Deteccion in 'Lsp.Deteccion.pas',
  Lsp.Puertas in 'Lsp.Puertas.pas',
  Lsp.JuicioDeForms in 'Lsp.JuicioDeForms.pas',
  Lsp.Mudanzas in 'Lsp.Mudanzas.pas',
  Lsp.ClausulaUses in 'Lsp.ClausulaUses.pas',
  Lsp.Capturas in 'Lsp.Capturas.pas',
  Lsp.JuecesDeArgumentos in 'Lsp.JuecesDeArgumentos.pas',
  Lsp.PuertaDeLaLlamada in 'Lsp.PuertaDeLaLlamada.pas',
  Lsp.PurgaDelArranque in 'Lsp.PurgaDelArranque.pas',
  Lsp.Conexiones in 'Lsp.Conexiones.pas',
  Lsp.BaseDeDatos in 'Lsp.BaseDeDatos.pas',
  Mcp.Tools.Db in 'Mcp.Tools.Db.pas',
  Lsp.ClienteHttp in 'Lsp.ClienteHttp.pas',
  Mcp.Tools.Api in 'Mcp.Tools.Api.pas',
  Lsp.ConPlazo in 'Lsp.ConPlazo.pas',
  Lsp.Progreso in 'Lsp.Progreso.pas',
  Lsp.EnCurso in 'Lsp.EnCurso.pas',
  Lsp.AliasDeLaLlamada in 'Lsp.AliasDeLaLlamada.pas',
  Lsp.MemoriaDeLaLlamada in 'Lsp.MemoriaDeLaLlamada.pas',
  Lsp.Cerrojos in 'Lsp.Cerrojos.pas',
  Lsp.Busqueda in 'Lsp.Busqueda.pas',
  Lsp.Rutinas in 'Lsp.Rutinas.pas',
  Lsp.JuezCompilador in 'Lsp.JuezCompilador.pas',
  Lsp.Tareas in 'Lsp.Tareas.pas';

{$R *.res}

var
  Host: TMcpHost;
  StdioTransport: TMCPStdioTransport;
  HttpServer: TMCPIdHTTPServer;
  ShutdownEvent: TEvent;

{ A mode switch is accepted as /x, -x or --x: the operator types it by hand and
  the three spellings are all reasonable. Install and uninstall are not ours:
  the RTL's service installer reads them (see the main block). LA regla de
  HasMode y de ModeValue: readonly y http se leian SOLO con '--', y
  '-readonly' o '/readonly' arrancaba en lectura-escritura sin decir nada (F7
  de la 1.30.1). }
function EsElModo(const AArg, AName: string): Boolean;
begin
  Result := SameText(AArg, '/' + AName) or SameText(AArg, '-' + AName) or
            SameText(AArg, '--' + AName);
end;

function HasMode(const AName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if EsElModo(ParamStr(I), AName) then
      Exit(True);
end;

{ ...y el numero que sigue al interruptor (http 3132), o ADefault. }
function ModeValue(const AName: string; ADefault: Integer): Integer;
var
  I: Integer;
begin
  Result := ADefault;
  for I := 1 to ParamCount - 1 do
    if EsElModo(ParamStr(I), AName) then
      Exit(StrToIntDef(ParamStr(I + 1), ADefault));
end;

function ConsoleCtrl(dwCtrlType: DWORD): BOOL; stdcall;
begin
  Result := True;
  if Assigned(ShutdownEvent) then
    ShutdownEvent.SetEvent;
end;

procedure RunTerminal;
begin
  // stdout is the MCP channel in stdio mode: every log line goes to stderr.
  TLogger.UseStdErr := True;
  TLogger.LogToConsole := True;
  TLogger.MinLogLevel := TLogLevel.Info;
  IsMultiThread := True;

  Host := TMcpHost.Create;
  try
    Host.Wire;
    Host.LogStartupNotes; // con el --readonly, que fija el bloque principal

    if HasMode(TRANSPORTE_HTTP) then
    begin
      GTransporteServidor := TRANSPORTE_HTTP;
      TLogger.Info(MsgFmt(SL_SYS_SERVICE_HTTP_FMT, [Host.Settings.ServerVersion,
        ModeValue(TRANSPORTE_HTTP, Host.Settings.Port).ToString,
        Host.Settings.Endpoint]));
      ShutdownEvent := TEvent.Create(nil, True, False, '');
      try
        SetConsoleCtrlHandler(@ConsoleCtrl, True);
        HttpServer := Host.CreateHttpServer(ModeValue(TRANSPORTE_HTTP, 0));
        try
          // el aviso de "solo localhost" es de StartupNotes (Lsp.Host), con
          // la misma condicion que decide el bind en CreateHttpServer
          HttpServer.Start;
          TLogger.Info(MsgText(SL_SYS_READY_CTRL_STOP));
          ShutdownEvent.WaitFor(INFINITE);
          HttpServer.Stop;
        finally
          HttpServer.Free;
        end;
      finally
        ShutdownEvent.Free;
      end;
    end
    else
    begin
      TLogger.Info(MsgFmt(SL_SYS_SERVICE_STDIO_FMT, [Host.Settings.ServerVersion]));
      StdioTransport := TMCPStdioTransport.Create(Host.Registry, Host.Core);
      try
        StdioTransport.Run; // returns on stdin EOF (client disconnected)
      finally
        StdioTransport.Free;
      end;
    end;
  finally
    Host.Free;
  end;
  TLspSession.Shutdown; // stop every DelphiLSP child before exiting
end;

procedure RunTray;
begin
  // A console application that is about to become a window: let the console
  // go, or the tray app drags an empty black box around for its whole life.
  // (The apptype is CONSOLE because the stdio transport needs it - see the
  // header of this file.)
  FreeConsole;
  TLogger.LogToConsole := False;
  IsMultiThread := True;
  Vcl.Forms.Application.Initialize;
  Vcl.Forms.Application.MainFormOnTaskbar := False;
  Vcl.Forms.Application.ShowMainForm := False; // the tray icon IS the UI
  Vcl.Forms.Application.CreateForm(TFormTray, FormTray);
  Vcl.Forms.Application.Run;
end;

procedure RunService;
begin
  // No console and no window: the log goes to disk (Lsp.LogSink, started by
  // TMcpHost as in every mode) and a start that fails to the event log too.
  // Never the console - under the SCM there is none, and writing to it raises
  // an I/O error that would kill the start.
  TLogger.LogToConsole := False;
  IsMultiThread := True;
  if not Vcl.SvcMgr.Application.DelayInitialize or
     Vcl.SvcMgr.Application.Installing then
    Vcl.SvcMgr.Application.Initialize;
  // The VCL application object has NO window in this exe: it is
  // {$APPTYPE CONSOLE} (the stdio transport needs it) and
  // TApplication.CreateHandle does nothing when IsConsole. The service
  // framework ends the main loop by POSTING WM_QUIT TO THAT WINDOW
  // (TServiceStartThread.DoTerminate), and a message posted to window 0
  // goes to the queue of the thread that posts it: the main thread never
  // left its loop, and after every stop the process stayed until the SCM
  // ended it thirty seconds later, with no finalization run. Measured
  // 2026-09-30: "stopped" in the log 1.5 s after sc stop and the process
  // gone at 31 s, three deploys out of three; a copy started by hand with
  // --service never left, one thread alive after thirty seconds. So
  // the application is given a window, one of this thread.
  Vcl.Forms.Application.Handle := CreateWindowEx(0, 'STATIC', nil, 0, 0, 0, 0, 0,
    HWND_MESSAGE, 0, HInstance, nil);
  Vcl.SvcMgr.Application.CreateForm(TDelphiLspMcpService, DelphiLspMcpService);
  Vcl.SvcMgr.Application.Run;
end;

begin
  try
    // antes de lanzar nada, y en los tres modos
    SacaLaCarpetaActualDeLasDll;
    SoloLaCasaYElSistemaParaLasDll;
    // --readonly vale en los tres modos, como dice la cabecera: solo lo leia
    // RunTerminal, y "/gui --readonly" o "/service --readonly" arrancaban en
    // lectura-escritura sin decir nada (la familia de F7, revisores de la 1.30.1).
    // Es del proceso, antes de que ningun host atienda; el aviso lo da cada host
    // al arrancar (LogStartupNotes)
    if HasMode('readonly') then
      SetProcessReadOnly(True);
    // /install and /uninstall are TServiceApplication's own switches, so they
    // have to reach the service branch too - otherwise installing the service
    // would just start a terminal. Y quien dice si este arranque instala es SU
    // juez (Installing: FindCmdLineSwitch, '/x' o '-x'): HasMode aceptaba tambien
    // '--install', entraba aqui y el instalador no lo reconocia - no instalaba
    // nada, en silencio (forma 12 del revisor del paisaje de la 1.26).
    // la rama elegida es la que cuenta delphi_workspace (un solo lector)
    if HasMode(SERVICE_MODE) or Vcl.SvcMgr.Application.Installing then
    begin
      GModoServidor := SERVICE_MODE;
      GTransporteServidor := TRANSPORTE_HTTP;
      RunService;
    end
    else if HasMode('install') or HasMode('uninstall') then
    begin
      // '--install' o '--uninstall': se dice, en la consola de quien lo tecleo (el
      // log aun no esta), y no se arranca otra cosa
      Writeln(ErrOutput, MsgText(SE_SERVICIO_INTERRUPTOR_DOBLE_GUION));
      ExitCode := 2;
    end
    else if HasMode('gui') or HasMode(MODO_BANDEJA) then
    begin
      GModoServidor := MODO_BANDEJA;
      GTransporteServidor := TRANSPORTE_HTTP;
      RunTray;
    end
    else
      RunTerminal;
  except
    on E: Exception do
    begin
      TLogger.Error(E);
      ExitCode := 1;
    end;
  end;
end.
