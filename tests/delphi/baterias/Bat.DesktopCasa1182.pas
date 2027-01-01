unit Bat.DesktopCasa1182;

{ La captura de delphi_desktop sin out=, trabajo nuestro (1.18.2, puntos 2i
  y 2af).

  Sin out=, la captura es nuestra: se baja a nuestra casa de capturas (la
  temporal del servidor, por workspace y agente) y se devuelve; nunca toca el
  workspace. Hasta la 1.18.2 la casa estaba en el __delphi-temp de la primera
  raiz escribible y la colocaba un escritor que preguntaba a la jaula: a un
  agente confinado la jaula le niega __delphi-temp y, sin raiz escribible, la
  temporal del servidor esta fuera de las raices. Medido contra el Zorin el
  11-oct-2026: DESK-019 en los dos (con GUARD-015 y GUARD-002 dentro).

  Necesita el Zorin encendido (perfil zorin-desktop, u otro con
  MCP_BATERIAS_PERFIL_ESCRITORIO=<perfil>) con una
  sesion grafica, y que se pida (MCP_BATERIAS_DESTINO_REAL=1, V52 de la 1.23:
  una bateria no despliega su nodo en un destino real salvo que se le pida):
  si no se pide o no contesta, la bateria lo dice (NOTA) y solo mide D0c.
  Solo captura: nunca pulsa ni teclea en su escritorio. Por stdio la captura
  sin out= viaja EN LINEA (2ai): se mide por la respuesta (consumed) y por la
  carpeta del agente en nuestra casa.

    D0c sin destino (un perfil que no existe): inline=false sin out= por stdio
        se niega (CAPT-012) ANTES de la puerta de control remoto (2ai)
    D0  control: raiz escribible, sin out=: la captura en nuestra casa, nada en la raiz
    D0b inline=false sin out= contra el Zorin: CAPT-012 y nada en la casa (2ai)
    D1  agente confinado, sin out=: en nuestra casa, con su carpeta (antes DESK-019)
    D2  sin raiz escribible, sin out=: en nuestra casa (antes DESK-019)
    D3  confinado y con window= (el recorte, que se coloca desde memoria):
        en su casa, con el tamano de la ventana; si el Zorin no tiene ninguna
        ventana con rectangulo, NOTA
    D4  control de la jaula: un out= fuera de las raices se sigue negando
    D4c el mismo, sin destino (la jaula del out= va antes de nada remoto): se mide siempre
    D4b confinado y con out= en SU carpeta: se coloca alli (el out= es del
        agente y lo juzga la jaula, no la casa: colocarlo con el lugar de la
        casa lo negaria)
    D5  la raiz en 8.3 y su entrada de ReadOnlyPaths en largo: la captura en la
        temporal del servidor, NO dentro de la raiz de solo lectura (la casa
        comparaba ReadOnlyPaths por su texto crudo; revisor del 2i, medido)
    En cada una, ninguna carpeta de descarga (__tmp-) se queda en la casa.

  De tests\python\test_desktop_casa_1182.py. }

interface

implementation

uses
  Lsp.Papelera, System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDesktopCasa1182 = class(TPrueba)
  strict private
    Perfil, Solo, Srvdir, Host: string;
    function Servidor(const AEntorno: TArray<string>): TCliente;
    function Captura(ACliente: TCliente; const AMas: array of const): string;
    function EnCasa(const R: string): Boolean;
    function DeLaCasa: TArray<string>;
    function Bajadas: TArray<string>;
    procedure ContraElDeVerdad;
  public
    procedure Mide; override;
  end;

{ Uno con el control de escritorio abierto a todo, y el agente ana. }
function TDesktopCasa1182.Servidor(const AEntorno: TArray<string>): TCliente;
begin
  var Suyo: TArray<string> := ['DELPHI_MCP_ALLOW_REMOTE_RUN=1', 'DELPHI_MCP_REMOTE_RUN_PROJECTS=all', 'DELPHI_MCP_DESKTOP_HOSTS=*'];
  if Host <> '' then
    Suyo := Suyo + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  Result := Arranca(Suyo + AEntorno, 240, '', '', 'ana');
end;

{ En linea y pequena: por stdio una captura sin out= solo sale asi (2ai de la 1.18.2). Que cayo en NUESTRA casa lo dice consumed (solo
  se consume una nuestra) y la carpeta del agente que alli queda. }
function TDesktopCasa1182.Captura(ACliente: TCliente; const AMas: array of const): string;
begin
  Result := ACliente.Call('delphi_desktop', Con(Dic(['command', 'screenshot', 'profile', Perfil, 'maxwidth', 320]), AMas), 240);
end;

function TDesktopCasa1182.EnCasa(const R: string): Boolean;
begin
  Result := not Fallo(R) and TJson.De(R)['consumed'].Si and TJson.De(R).Trae('inlineScale');
end;

{ Las capturas que hay en nuestra casa. }
function TDesktopCasa1182.DeLaCasa: TArray<string>;
begin
  Result := LosQue(Ficheros(CasaDeCapturas(Srvdir), '*.png', True), function(const F: string): Boolean
    begin
      Result := ExtractFileName(ExtractFileDir(F)) = 'desktop';
    end);
end;

{ Las carpetas de descarga que se hubieran quedado. }
function TDesktopCasa1182.Bajadas: TArray<string>;
begin
  var Masca := CadenaDelFuente('Server/Lsp.Casa.pas', 'DESCARGA_PREFIJO') + '*';
  Result := Entradas(Jaula, Masca) + Entradas(Srvdir, Masca) + Entradas(Solo, Masca);
end;

procedure TDesktopCasa1182.Mide;
begin
  // el perfil del destino real lo nombra quien pide medir contra el
  Perfil := UnoUOtro(GetEnvironmentVariable('MCP_BATERIAS_PERFIL_ESCRITORIO'), 'zorin-desktop');
  if DestinoRealPedido then
    Host := HostDePerfil(Perfil);
  Solo := Base + '\solo';
  CreaCarpeta(Solo);
  Srvdir := ExtractFileDir(Exe);
  // el nodo viaja con el servidor
  NodoJunto(Srvdir, NODOS);
  // servidor A: raiz escribible. D0c: la negativa del 2ai no necesita destino - llega antes de la puerta de control remoto - y se mide
  // siempre
  var S := Servidor(nil);
  var R0 := S.Call('delphi_desktop', ['command', 'screenshot', 'profile', 'zz-no-existe', 'inline', False], 60);
  Check('D0c inline=false sin out= por stdio, sin destino: CAPT-012 ANTES de la puerta de control remoto (2ai)', Abre(R0,
    SR_CAPTURE_SIN_SALIDA), Copy(R0, 1, 300));
  // D4c: la jaula del out= va ANTES de nada remoto: se mide siempre, sin destino
  R0 := S.Call('delphi_desktop', ['command', 'screenshot', 'profile', 'zz-no-existe', 'out', Solo + '\x.png'], 60);
  Check('D4c sin destino: un out= fuera de las raices lo niega la jaula (GUARD-002), sin dejar nada', Abre(R0, SR_JAIL_FMT) and
    not Existe(Solo + '\x.png'), Copy(R0, 1, 300));
  if not DestinoRealPedido then
    NoMide(Format('destino real no pedido (%s=1): una bateria no despliega su nodo en uno salvo que se le pida; solo D0c y D4c',
      [DESTINO_REAL]));
  if Host = '' then
    NoMide(Format('sin el perfil %s en esta maquina', [Perfil]));
  // vivo = su status dice reachable (desde la 1.22.1 un destino caido es reachable=false, no un fallo)
  if not TJson.De(S.Call('delphi_desktop', ['command', 'status', 'profile', Perfil], 120))['reachable'].Si then
    NoMide(Format('el destino real no contesta (perfil %s)', [Perfil]));
  ContraElDeVerdad;
end;

procedure TDesktopCasa1182.ContraElDeVerdad;
begin
  var TempJaula := Jaula + '\' + TEMPORALES;
  var R := Captura(Srv, []);
  Check('D0 control: raiz escribible, sin out=: en nuestra casa, nada en la raiz, sin bajada que se quede', EnCasa(R) and (DeLaCasa = nil) and
    not Existe(TempJaula) and (Bajadas = nil), Dice([Copy(R, 1, 300), Junta(DeLaCasa), Junta(Bajadas)]));
  // 2ai de la 1.18.2: inline=false sin out= por stdio no tendria por donde salir: se niega ANTES de ir al destino
  var R2 := Captura(Srv, ['inline', False]);
  Check('D0b inline=false sin out= por stdio: CAPT-012 antes de ir al destino, nada en nuestra casa (2ai)', Rechazado(R2) and
    Es(R2, SR_CAPTURE_SIN_SALIDA) and (DeLaCasa = nil), Copy(R2, 1, 300));
  var Titulo := '';
  for var V in TJson.De(R)['windows'].Lista do
    if (Titulo = '') and V['title'].Algo and (V['w'].Algo or V['width'].Algo) then
      Titulo := V['title'].Txt;
  // D4: el out= es del agente y lo juzga la jaula, como siempre
  R := Captura(Srv, ['out', Solo + '\x.png']);
  Check('D4 control de la jaula: un out= fuera de las raices se sigue negando, sin dejar nada', Es(R, SR_JAIL_FMT) and
    not Existe(Solo + '\x.png'), Copy(R, 1, 300));
  Cierra(Srv);
  // servidor B: agente confinado. La carpeta de ana la dejo D0: sin borrarla, mirar si esta pasaria en vacio (revisor del 2ai)
  var CasaAna := CasaDeCapturas(Srvdir, 'ana', '') + '\desktop';
  if Existe(CasaAna) then
    Borra(CasaAna);
  var S := Servidor(['DELPHI_MCP_AGENT_CONFINEMENT=1']);
  R := Captura(S, []);
  Check('D1 agente confinado, sin out=: en nuestra casa, con su carpeta, nada en la raiz (antes DESK-019)', EnCasa(R) and (DeLaCasa = nil) and
    TDirectory.Exists(CasaAna) and not Existe(TempJaula) and (Bajadas = nil), Dice([Copy(R, 1, 400), Junta(DeLaCasa), Junta(Bajadas)]));
  var Suya := Jaula + '\ana\caps';
  R := Captura(S, ['out', Suya + '\']);
  Check('D4b confinado y con out= en SU carpeta: se coloca alli (lo juzga la jaula)', not Fallo(R) and (Length(Ficheros(Suya, '*.png')) = 1) and
    (Bajadas = nil), Dice([Copy(R, 1, 400), Junta(Ficheros(Suya, '*.png')), Junta(Bajadas)]));
  if Titulo <> '' then
  begin
    R := Captura(S, ['window', Titulo]);
    Check('D3 confinado y con window=: el recorte en su casa', EnCasa(R) and (DeLaCasa = nil) and TJson.De(R)['croppedFrom'].Algo and
      TJson.De(R)['origin'].Hay, Dice([Titulo, Copy(R, 1, 400), Junta(DeLaCasa)]));
  end
  else
    Writeln('NOTA D3 sin medir: el destino no lista ninguna ventana con rectangulo (window= necesita una)');
  Cierra(S);
  // servidor C: sin raiz escribible
  S := Servidor(['DELPHI_MCP_ROOTS=' + Solo, 'DELPHI_MCP_READONLY_PATHS=' + Solo]);
  R := Captura(S, []);
  Check('D2 sin raiz escribible, sin out=: la captura en nuestra casa (antes DESK-019)', EnCasa(R) and (DeLaCasa = nil) and (Bajadas = nil),
    Dice([Copy(R, 1, 400), Junta(DeLaCasa), Junta(Bajadas)]));
  Cierra(S);
  // servidor D: la raiz en 8.3 y su entrada de solo lectura en largo
  var EnCorto := Corta(Solo);
  S := Servidor(['DELPHI_MCP_ROOTS=' + EnCorto, 'DELPHI_MCP_READONLY_PATHS=' + Larga(Solo)]);
  R := Captura(S, []);
  Check('D5 la raiz en 8.3 y su entrada en largo: en nuestra casa, NO dentro de la raiz', (EnCorto <> '') and not SameText(EnCorto, Larga(Solo)) and
    EnCasa(R) and (DeLaCasa = nil) and not Existe(Solo + '\' + TEMPORALES), Dice([Copy(R, 1, 400), Junta(DeLaCasa)]));
  Cierra(S);
end;

initialization
  Apunta('desktop_casa_1182', 'desktop casa 1182', TDesktopCasa1182);

end.
