unit Bat.EscritorioPermiso125;

{ V90: ver y actuar en un escritorio es un permiso por HOST, con su propio sitio.

  Era una entrada por NOMBRE (McpDesktopNode) en RemoteRunProjects, una lista de rutas de proyectos: un permiso
  disfrazado de proyecto, que ademas no distinguia destinos ni ver de teclear, y que `all` concedia sin nombrarlo.
  Ahora DesktopAllowedHosts (ver y actuar) y DesktopViewHosts (screenshot y status), por el host del perfil, y hacen
  falta ademas de RemoteHosts, que dice a donde llega un perfil. Contra paclient_stub, sin red ni escritorio: lo que se
  mide es la puerta, asi que un gesto que la pasa puede fallar despues por cualquier otra cosa.

  Sin escritorio DE VERDAD desde el 23-nov-2026: los perfiles de prueba son Win64 y el stub arrancaba el lanzador real
  con el nodo real, en ESTA maquina - tap y double-tap en (1,1), "hola" e Intro en el escritorio de quien corriera la
  bateria (David: desmaximizaba la ventana que tenia delante). Ahora la scratch lleva _sin_trabajos, el modo del stub
  para esto (recibe los ficheros y no arranca nada), y cada gesto que pasa la puerta tiene que volver con su E0003.

  De tests\python\test_escritorio_permiso_125.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NIEGA = SR_DESKTOP_HOST_DENIED_FMT;

type
  TEscritorioPermiso125 = class(TPrueba)
  strict private
    FEntorno: TArray<string>;
    FCuantos: Integer;
    FLog: string;
    function Servidor(const AExtra: TArray<string>): TCliente;
    function Pide(ASrv: TCliente; const ACmd, APerfil: string; const AArgs: TJson; const AProyecto: string = ''): string;
    function LlamadasAlStub: Integer;
  public
    procedure Mide; override;
  end;

function TEscritorioPermiso125.Servidor(const AExtra: TArray<string>): TCliente;
begin
  Inc(FCuantos);
  var D := Base + Format('\srv%d', [FCuantos]);
  var ElExe := CopiaExe(D, []);
  NodoJunto(D, NODOS); // con el nodo de escritorio: _sin_trabajos, nada arranca
  Result := Arranca(FEntorno + AExtra, 120, '', ElExe);
end;

function TEscritorioPermiso125.Pide(ASrv: TCliente; const ACmd, APerfil: string; const AArgs: TJson; const AProyecto: string): string;
begin
  var A := Mas(AArgs, ['command', ACmd, 'profile', APerfil]);
  if AProyecto <> '' then
    A := Mas(A, ['project', AProyecto]);
  Result := ASrv.Call('delphi_desktop', Con(A, []), 120);
end;

{ Las lineas del registro del paclient de mentira: una por llamada (MCP_STUB_LOG). "Paso la puerta" es sin su negativa Y con una
  llamada mas aqui: "no sale la negativa" a secas lo daba tambien un INTERNAL o la negativa de otra puerta antes de esta (revisor de
  baterias de la 1.27). }
function TEscritorioPermiso125.LlamadasAlStub: Integer;
begin
  Result := 0;
  if TFile.Exists(FLog) then
    Result := Length(Lineas(Crudo(FLog)));
end;

procedure TEscritorioPermiso125.Mide;
const
  NADA = '{}';
var
  Antes: Integer;
  T: string;
  S: TCliente;
begin
  var Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  var Scratch := Base + '\scratch';
  // un destino que recibe los ficheros y donde NADA arranca (Bat.Paclient): ni un gesto en el escritorio de esta maquina
  Escribe(Scratch + '\_sin_trabajos', 'x');
  // 192.0.2.x (TEST-NET): nada los marca, contesta el paclient de mentira
  var Hosts := Dic(['actua', '192.0.2.10', 'mira', '192.0.2.11', 'nada', '192.0.2.12']);
  var Appdata := '';
  for var P in Hosts.Textos do
    Appdata := AppdataPerfil(Base, P, Hosts[P].Txt);
  FLog := Base + '\paclient.log';
  FEntorno := ['DELPHI_MCP_ROOTS=' + Raiz, 'APPDATA=' + Appdata, 'DELPHI_MCP_PACLIENT=' + PaclientFalso, 'MCP_STUB_SCRATCH=' + Scratch,
    'MCP_STUB_LOG=' + FLog, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1', 'DELPHI_MCP_REMOTE_HOSTS=*'];
  // los gestos: del lado cerrado de la puerta, un host que solo mira los niega. key con un NOMBRE de tecla: con code=1 pasaba la
  // puerta y lo negaba DESK-010 despues, y "pasa la puerta" salia verde sobre esa negativa (revisor de baterias de la 1.27)
  var Gestos := Dic(['tap', Obj(['x', '1', 'y', '1']), 'double-tap', Obj(['x', '1', 'y', '1']), 'scroll',
    Obj(['x', '1', 'y', '1', 'clicks', '1']), 'hover', Obj(['x', '1', 'y', '1']), 'type', Obj(['text', 'hola']), 'key',
    Obj(['code', 'enter']), 'overview', Obj([]), 'raise', Obj(['window', 'x'])]);
  var Ver := Dic(['status', Obj([]), 'screenshot', Obj(['out', Raiz + '\c.png', 'inline', False])]);
  S := Servidor(['DELPHI_MCP_DESKTOP_HOSTS=' + Hosts['actua'].Txt + ', OTRO.example', 'DELPHI_MCP_DESKTOP_VIEW_HOSTS=' + Hosts['mira'].Txt]);
  for var Cmd in Ver.Textos + Gestos.Textos do
  begin
    Antes := LlamadasAlStub;
    T := Pide(S, Cmd, 'actua', (if Ver.Trae(Cmd) then Ver[Cmd] else Gestos[Cmd]));
    Check(Format('un host de DesktopAllowedHosts: %s pasa la puerta', [Cmd]), not Es(T, NIEGA) and (LlamadasAlStub > Antes),
      Copy(T, 1, 300));
    if Gestos.Trae(Cmd) then
      Check(Format('...y %s no arranca nada en ESTA maquina: su trabajo lo niega el stub (E0003)', [Cmd]), T.Contains('E0003'),
        Copy(T, 1, 300));
  end;
  for var Cmd in Ver.Textos do
  begin
    Antes := LlamadasAlStub;
    T := Pide(S, Cmd, 'mira', Ver[Cmd]);
    Check(Format('un host de DesktopViewHosts: %s pasa la puerta', [Cmd]), not Es(T, NIEGA) and (LlamadasAlStub > Antes), Copy(T, 1, 300));
  end;
  for var Cmd in Gestos.Textos do
  begin
    Antes := LlamadasAlStub;
    T := Pide(S, Cmd, 'mira', Gestos[Cmd]);
    Check(Format('un host de DesktopViewHosts: %s se niega, sin una sola llamada al destino', [Cmd]), Es(T, NIEGA) and
      T.Contains('act on') and T.Contains(Hosts['mira'].Txt) and (LlamadasAlStub = Antes), Copy(T, 1, 300));
  end;
  for var Cmd in Ver.Textos + Gestos.Textos do
  begin
    Antes := LlamadasAlStub;
    T := Pide(S, Cmd, 'nada', (if Ver.Trae(Cmd) then Ver[Cmd] else Gestos[Cmd]));
    Check(Format('un host de ninguna lista: %s se niega, sin una sola llamada al destino', [Cmd]), Es(T, NIEGA) and
      (LlamadasAlStub = Antes), Copy(T, 1, 300));
  end;
  T := Pide(S, 'status', 'nada', TJson.De(NADA));
  Check('la negativa dice que escribir y donde', TraeTodas(T, ['DesktopAllowedHosts', 'DesktopViewHosts', 'settings.ini', 'see']),
    Copy(T, 1, 400));
  Cierra(S);
  // lo de antes ya no concede: ni el nombre del nodo ni el comodin de los proyectos
  for var Valor in ['McpDesktopNode', 'all', '*'] do
  begin
    S := Servidor(['DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Valor]);
    T := Pide(S, 'status', 'actua', TJson.De(NADA));
    Check(Format('RemoteRunProjects=%s ya no da el escritorio', [Valor]), Es(T, NIEGA) and T.Contains('no longer'), Copy(T, 1, 300));
    Cierra(S);
  end;
  // el comodin de las listas de hosts, como en las otras cuatro
  S := Servidor(['DELPHI_MCP_DESKTOP_VIEW_HOSTS=*']);
  Antes := LlamadasAlStub;
  T := Pide(S, 'status', 'nada', TJson.De(NADA));
  Check('DesktopViewHosts=*: mira en cualquiera', not Es(T, NIEGA) and (LlamadasAlStub > Antes), Copy(T, 1, 300));
  Antes := LlamadasAlStub;
  T := Pide(S, 'tap', 'nada', Gestos['tap']);
  Check('...y sigue sin actuar', Es(T, NIEGA) and (LlamadasAlStub = Antes), Copy(T, 1, 300));
  Cierra(S);
  S := Servidor(['DELPHI_MCP_DESKTOP_HOSTS=*']);
  Antes := LlamadasAlStub;
  T := Pide(S, 'tap', 'nada', Gestos['tap']);
  Check('DesktopAllowedHosts=*: actua en cualquiera', not Es(T, NIEGA) and (LlamadasAlStub > Antes), Copy(T, 1, 300));
  Check('...sin arrancar nada en ESTA maquina (E0003 del stub)', T.Contains('E0003'), Copy(T, 1, 300));
  Cierra(S);
  // RemoteHosts sigue haciendo falta: son dos preguntas
  S := Servidor(['DELPHI_MCP_REMOTE_HOSTS=192.0.2.99', 'DELPHI_MCP_DESKTOP_HOSTS=' + Hosts['actua'].Txt]);
  T := Pide(S, 'status', 'actua', TJson.De(NADA));
  Check('en DesktopAllowedHosts y no en RemoteHosts: se niega por RemoteHosts', Es(T, SR_PASERVER_HOST_DENIED_FMT), Copy(T, 1, 300));
  Cierra(S);
  // project= (desarrollar el nodo) tambien pasa por el host: el escritorio es el mismo
  var Nodo := Raiz + '\Nodo.dproj';
  Escribe(Nodo, '<Project/>');
  S := Servidor(['DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Nodo, 'DELPHI_MCP_DESKTOP_HOSTS=' + Hosts['actua'].Txt,
    'DELPHI_MCP_DESKTOP_VIEW_HOSTS=' + Hosts['mira'].Txt]);
  T := Pide(S, 'status', 'nada', TJson.De(NADA), Nodo);
  Check('project= en un host sin permiso: se niega', Es(T, NIEGA), Copy(T, 1, 300));
  Antes := LlamadasAlStub;
  T := Pide(S, 'status', 'actua', TJson.De(NADA), Nodo);
  Check('project= en un host con permiso: pasa la puerta', not Es(T, NIEGA) and (LlamadasAlStub > Antes), Copy(T, 1, 300));
  // ...y project= ejecuta ese proyecto en el destino: no es mirar, aunque el comando sea status
  T := Pide(S, 'status', 'mira', TJson.De(NADA), Nodo);
  Check('project= en un host de ninguna lista de actuar: se niega', Es(T, NIEGA) and T.Contains('act on'), Copy(T, 1, 300));
  // remote-run es otra pregunta: el proyecto, no el escritorio
  T := S.Call('delphi_paserver', ['command', 'remote-run', 'profile', 'nada', 'project', Nodo], 120);
  Check('remote-run no pide el permiso del escritorio', not Es(T, NIEGA), Copy(T, 1, 300));
  // ...y sin proyecto sigue pidiendolo: quitar el nodo de esa puerta no le abre un hueco
  T := S.Call('delphi_paserver', ['command', 'remote-run', 'profile', 'actua'], 120);
  Check('remote-run sin project sigue negado', Rechazado(T) and not Es(T, NIEGA), Copy(T, 1, 300));
end;

initialization
  Apunta('escritorio_permiso_125', 'desktop permission 1.25 battery', TEscritorioPermiso125);

end.
