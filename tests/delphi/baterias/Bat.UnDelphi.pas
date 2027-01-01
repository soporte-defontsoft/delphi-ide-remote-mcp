unit Bat.UnDelphi;

{ Un servidor, un Delphi (5-oct-2026).

  David: la version de Delphi es del SERVIDOR y sale de su settings.ini y de
  nada mas - [Server] DelphiVersion, al lado de Port -; sin la clave, la mas
  moderna con DelphiLSP, y el servidor la ESCRIBE en su ini al arrancar: desde
  ahi manda la clave. Sin su Delphi NO arranca ("es un servidor MCP para
  Delphi"). Nada de esta bateria se escribe a mano: las instalaciones, sus
  nombres y su build los dice el propio servidor (delphi_installs).

    U1  sin [Server] DelphiVersion: arranca con la mas moderna, ESCRIBE la clave
        en su settings.ini (una linea, dentro de [Server]) y lo dice en el log;
        el resto del fichero queda byte a byte (CRLF y los acentos que mas
        facil se rompen: Í Ð Ý caen en los huecos de CP1252). El log lista CADA
        instalacion, linea entera, con la clave que el operador copiaria, y
        marca la del servidor
    U2  [Workspace.x] DelphiVersion= ya no se lee y el log lo avisa; de una
        seccion que se ignora entera (sin token) no se dice. Y quien lo tenia
        queria una version: la mas nueva NO se fija en [Server] por el
    U3  segundo arranque en esa misma carpeta: la clave ya esta y manda ella
        ("pinned by"), sin volver a escribir: el ini no se toca
    U4  [Server] DelphiVersion=37 (sin decimal): activa y pedida la 37.0; el
        ini no se toca
    U5  [Server] DelphiVersion=<una que NO esta>: el servidor NO arranca - no
        escucha y sale con codigo 1 - y lo que escribe dice por que y que
        claves sirven aqui; el ini no se toca
    U6  DELPHI_MCP_DELPHI_VERSION ya no existe (David: "de variables de
        Windows, nada"): puesta en el entorno, no cambia nada
    U7  sin settings.ini (el modo local de lanzamiento, por stdio): arranca con
        la mas moderna y NO crea un ini
    U8  el texto del update que apunto el instalador (InstalledUpdates, valor Main
        Product Update: "... Update 1" es la 13.1, "... Update 2" la 13.2, las
        dos 37.0) es solo una PISTA para el operador: sale tal cual en
        delphi_installs (installedUpdate) y en el log de arranque, y NO en
        delphi_workspace; se compara con el registro mismo
    U9  [Server] DelphiUpdate=13.2 lo DECLARA el operador (David, 5-oct-2026:
        hoy no decide nada, es prevision): sale en delphi_workspace
        (delphiUpdateRequested, desde la 1.33; era delphiUpdate), delphi_installs (requestedUpdate) y el log. Se declara
        a proposito uno que NO es el de esta maquina: se declara, no se deduce.
        U9b: la descripcion de delphi_installs nombra cada campo de su respuesta
        (requested y requestedUpdate se habian ido con el recorte de la 1.33)
    U10 DelphiUpdate=13,2 (otra forma que numero.numero): el log lo avisa y se
        ignora, como si no estuviera; sin la clave (U1), ningun update
    U11 un settings.ini con el BOM de UTF-8 justo delante de [Server]: Windows
        no ve esa cabecera y la seccion se pierde entera (Port, BindIP,
        DelphiVersion): NO arranca y dice por que; con un comentario delante
        el BOM no molesta, arranca y la clave entra en SU [Server]; a MITAD
        del fichero (un trozo pegado) tampoco arranca, y dice la linea. En
        UTF-16 big endian (FE FF) esa API no ve ninguna seccion: NO arranca
        (U11d); en UTF-16 little endian con su BOM si, y la clave se escribe
        en LE (U11e, el control). Uno que esta y NO se puede leer (abierto en
        exclusiva por otro proceso): arranca cerrado - nada de el en vigor -
        y lo dicen el log de arranque y delphi_workspace, sin tocarlo (U11f)
    U12 [Server] dos veces: Windows lee el primero y la version del operador
        puede estar en el otro - arranca, NO escribe la clave y lo dice
    U13 [Server] DelphiVersion=37,0 (la coma decimal de un teclado espanol) y
        37.00 (ceros de mas): la misma version, arranca y no toca el ini
        (1.15.0; antes no arrancaba: "si escribes mal, te aguantas?")

  Lo que NO mide, y por que: que cada tool use solo el Delphi del servidor y
  nunca el de otra instalacion necesita una maquina con DOS Delphi (aqui hay
  uno). Lo sostienen la revision de R1 (5-oct-2026, todos los sitios
  recorridos) y que todos pasan por un solo lector, DiscoverRadStudio.

  De tests\python\test_un_delphi.py. }

interface

implementation

uses
  Bat.Ide, System.Win.Registry, System.Math, System.SysUtils, Winapi.Windows, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;


{$TEXTBLOCK LF}

const
  TOKEN = 'un-delphi';
  BOM = #$EF#$BB#$BF;

type
  { Una instalacion, como la ensena delphi_installs. }
  TUnDelphi = class(TPrueba)
  strict private
    Servidor: TServidorHttp;
    C: THttp;                 // nil si no llego a escuchar
    Salio: Integer;           // con que codigo, si salio solo
    Salida: string;
    Nueva, Linea, Usa, Cuales, NoEsta: string;
    Todas_, ConLsp: TArray<TJson>;
    NuevaI: TJson;
    procedure Lanza(const AExe, ANombre: string; const AMas: TArray<string> = nil);
    procedure Apaga;
    function Mensajes: TArray<string>;
    function ElLog: string;
    function Lleva(const ALinea: string): Boolean;
    function UltimasDelLog: string;
    function Monta(const ANombre: string; const AIni: string): string;
    function IniBytes(const AServer: TArray<string>; const AExtra: TArray<string> = nil): string;
    function ElWorkspace: TJson;
    { Ese settings.ini no deja arrancar: ni escucha, sale con 1, lo dice con esos trozos y no se toca. }
    procedure NoArranca(const ANombre, AIni, AEtiqueta, AQue: string; const ATrozos: TArray<string>);
    procedure MideSinClave;
    procedure MideLoQueNoSeLee;
    procedure MideFijada;
    procedure MideCodificaciones;
    procedure MideIniAjeno;
    procedure MideLoDemas;
  public
    procedure Mide; override;
  end;

{ Un settings.ini en CRLF con una linea de comentario de acentos que se rompen facil, [Server] con esas lineas y el workspace de la bateria. }
function TUnDelphi.IniBytes(const AServer, AExtra: TArray<string>): string;
begin
  var Todo: TArray<string> := ['; prueba de bytes: Gestoría, Ñandú, Í Ð Ý, 10 €', '[Server]'];
  Todo := Todo + AServer + ['', '[Workspace.Op]', 'Token=' + TOKEN, 'Roots=' + Jaula];
  Todo := Todo + AExtra + [''];
  Result := AUtf8(string.Join(#13#10, Todo));
end;

{ La carpeta de un servidor nuevo con ese settings.ini; su exe. }
function TUnDelphi.Monta(const ANombre, AIni: string): string;
begin
  Result := CopiaExe(Base + '\' + ANombre, []);
  EscribeCrudo(ExtractFilePath(Result) + 'settings.ini', AIni);
end;

function IniDe(const AExe: string): string;
begin
  Result := Crudo(ExtractFilePath(AExe) + 'settings.ini');
end;

{ --http con su salida (el log de arranque) a un fichero. C es nil si no llego a escuchar, y Salio, con que codigo. }
procedure TUnDelphi.Lanza(const AExe, ANombre: string; const AMas: TArray<string>);
begin
  C := nil;
  Salio := -1;
  Salida := Base + '\' + ANombre + '.txt';
  var Puerto := PuertoLibre;
  try
    Servidor := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1'] + AMas, AExe, False, Salida);
    C := Cliente(Puerto, TOKEN, 120, ANombre);
  except
    on EBateria do
      Salio := UltimaParada;
  end;
end;

procedure TUnDelphi.Apaga;
begin
  C := nil;
  if Servidor <> nil then
    Para(Servidor);
end;

{ Las lineas del log de arranque sin la hora ni el nivel del logger. }
function TUnDelphi.Mensajes: TArray<string>;
begin
  Result := nil;
  // (en la pagina de la maquina: el motivo que da Windows va asi en la consola, y lo que se busca es ASCII)
  for var L in Lineas(Texto(Salida)) do
  begin
    var M := TRegEx.Match(L, '^\[[^\]]*\] \[[^\]]*\] ?(.*)$');
    Result := Result + [if M.Success then M.Groups[1].Value else L];
  end;
end;

function TUnDelphi.ElLog: string;
begin
  Result := string.Join(#10, Mensajes);
end;

{ El log lleva esa linea, entera. }
function TUnDelphi.Lleva(const ALinea: string): Boolean;
begin
  Result := MatchStr(ALinea, Mensajes);
end;

function TUnDelphi.UltimasDelLog: string;
begin
  Result := Cola(ElLog, 1500);
end;

function TUnDelphi.ElWorkspace: TJson;
begin
  Result := TJson.De(if C <> nil then C.Call('delphi_workspace', []) else '');
end;

{ Lo que una instalacion dice de si misma: 'RAD Studio 13, Update 1'. Con su numero de build detras del nombre, si AConBuild. }
function Quien(const AInfo: TJson; AConBuild: Boolean): string;
begin
  Result := (AInfo['name'].Txt + IfThen(AConBuild, ' ' + AInfo['build'].Txt)).Trim;
  if AInfo['installedUpdate'].Txt <> '' then
    Result := Result + IfThen(Result <> '', ', ') + AInfo['installedUpdate'].Txt;
end;

{ La linea de arranque de UNA instalacion, compuesta con el catalogo y con lo que la instalacion dice de si misma. }
function LineaDe(const AInfo: TJson; const ALaDelServidor: string): string;
begin
  var Suya := AInfo.Debe('version').Txt;
  var Q := UnoUOtro(Quien(AInfo, True), Suya);
  if not AInfo['delphilsp'].Algo then
    Exit(Format(SL_DISC_SIN_DELPHILSP_FMT, [Q, Suya]));
  Result := Format(SL_DISC_INSTALACION_FMT, [Q, Suya, IfThen(Suya = ALaDelServidor, SL_DISC_LA_DEL_SERVIDOR)]);
end;

{ '37.0 (RAD Studio 13, Delphi 13 and C++Builder 13 Update 1)': la version con lo que la instalacion dice de si misma. }
function NombreConVersion(const AInfo: TJson): string;
begin
  var Dice := Quien(AInfo, False);
  Result := AInfo.Debe('version').Txt + IfThen(Dice <> '', ' (' + Dice + ')');
end;

{ Lo que el instalador apunto como update de esa version, leido aqui del registro y no del servidor: el usuario primero y luego la maquina, como las
  busca el servidor. '' si no lo dice. }
function UpdateDelRegistro(const AVersion: string): string;
begin
  for var Raiz in [HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE] do
    for var Vista in [0, KEY_WOW64_32KEY] do
    begin
      var R := TRegistry.Create(KEY_READ or Vista);
      try
        R.RootKey := Raiz;
        if R.OpenKeyReadOnly('SOFTWARE\Embarcadero\BDS\' + AVersion + '\InstalledUpdates') and R.ValueExists('Main Product Update') then
          Exit(R.ReadString('Main Product Update').Trim);
      finally
        R.Free;
      end;
    end;
  Result := '';
end;

{ La linea esta DENTRO de [Server]: despues de su cabecera y antes de la siguiente seccion. }
function EnServer(const AIni, ALinea: string): Boolean;
begin
  var I := AIni.IndexOf('[Server]');
  var J := AIni.IndexOf(ALinea);
  var K := AIni.IndexOf(#10'[', I + 1);
  Result := (I >= 0) and (J > I) and ((K < 0) or (J < K));
end;

function SinUna(const AIni, ALinea: string): string;
begin
  Result := StringReplace(AIni, ALinea, '', []);
end;

function MasModerna(const A, B: string): Boolean;
begin
  var X := A.Split(['.']);
  var Y := B.Split(['.']);
  for var I := 0 to Min(High(X), High(Y)) do
    if X[I] <> Y[I] then
      Exit(X[I].ToInteger > Y[I].ToInteger);
  Result := Length(X) > Length(Y);
end;

procedure TUnDelphi.Mide;
begin
  MideSinClave;
  MideLoQueNoSeLee;
  MideFijada;
  MideCodificaciones;
  MideIniAjeno;
  MideLoDemas;
end;

procedure TUnDelphi.MideSinClave;
begin
  // U1 / U2
  var Ini1 := IniBytes(['SessionTimeoutMinutes=720'], ['', '[Workspace.SinToken]', 'Roots=' + Jaula, 'DelphiVersion=99.0']);
  var Exe1 := Monta('sin-clave', Ini1);
  Lanza(Exe1, 'sin-clave');
  Exige(C <> nil, 'el servidor sin clave no arranco: ' + UltimasDelLog);
  var Ins := TJson.De(C.Call('delphi_installs', []));
  Todas_ := Ins['installs'].Lista;
  ConLsp := LosQue(Todas_, function(const I: TJson): Boolean
    begin
      Result := I['delphilsp'].Algo;
    end);
  Exige(ConLsp <> nil, 'esta maquina no tiene ningun RAD Studio con DelphiLSP: ' + Copy(Ins.Txt, 1, 300));
  // la mas moderna, calculada AQUI por su numero (no el orden de la lista del servidor: el check seria circular); con una sola instalacion no se mide
  // cual es la mas moderna, y el titulo lo dice (revisores, 6-oct-2026)
  NuevaI := ConLsp[0];
  for var I in ConLsp do
    if MasModerna(I['version'].Txt, NuevaI['version'].Txt) then
      NuevaI := I;
  Nueva := NuevaI['version'].Txt;
  Cuales := IfThen(Length(ConLsp) > 1, Format('la mas moderna de %d con DelphiLSP', [Length(ConLsp)]),
    'la UNICA con DelphiLSP (con una sola no se mide cual es la mas moderna)');
  for var V in ['99.0', '22.0', '23.0'] do
    if not Alguno(Todas_, function(const I: TJson): Boolean
      begin
        Result := I['version'].Txt = V;
      end) then
      NoEsta := V;
  var Ws := ElWorkspace;
  Linea := 'DelphiVersion=' + Nueva + #13#10;
  var Escrito := IniDe(Exe1);
  Check(Format('U1 sin clave: activa %s (%s), y desde ya es la pedida', [Cuales, Nueva]), (Ws['activeDelphi'].Txt = Nueva) and
    (Ws['delphiVersionRequested'].Txt = Nueva) and (Ins['activeForLsp'].Txt = Nueva), Copy(Ws.Txt, 1, 300));
  Check('U1 ...la ESCRIBE en su settings.ini, una linea dentro de [Server]', (Veces(Linea, Escrito) = 1) and EnServer(Escrito, Linea),
    Copy(Escrito, 1, 300));
  Check('U1 ...y el resto del fichero queda byte a byte (CRLF, Í Ð Ý, €)', SinUna(Escrito, Linea) = Ini1, Copy(Escrito, 1, 300));
  Check('U1 ...y el log dice que la escribio', Lleva(Format(SL_DISC_ESCRITA_FMT, [Nueva])), UltimasDelLog);
  // 5-oct-2026, en produccion: su propia escritura salia como "settings.ini editado despues de arrancar, reinicia" (SYS-001). Lo escrito ESTA cargado
  Check('U1 ...y su propia escritura no es un ini editado: delphi_workspace sin SYS-001', Ws['server']['version'].Algo and
    not Ws['server'].Trae('settingsChangedNote'), Copy(Ws['server'].Txt, 1, 400));
  var Faltan := '';
  for var I in Todas_ do
    if not Lleva(LineaDe(I, Nueva)) then
      Faltan := Faltan + LineaDe(I, Nueva) + ' / ';
  Check('U1 el log lista CADA instalacion, linea entera, con la clave que copiaria el operador', Faltan = '', Copy(Faltan, 1, 400));
  Usa := Format(SL_DISC_USA_FMT, [NombreConVersion(NuevaI), SL_DISC_POR_CLAVE]);
  Check(Format('U1 ...y cual usa: "DelphiVersion=%s (nombre), pinned by [Server] DelphiVersion"', [Nueva]), Lleva(Usa), UltimasDelLog);
  Check('U2 ...pero de una seccion que se ignora entera (sin token) no se dice', Lleva(Format(SL_GUARD_SIN_TOKEN_IGNORADA_FMT, ['SinToken'])) and
    not Lleva(Format(SL_GUARD_DELPHIVERSION_EN_WORKSPACE_FMT, ['SinToken'])), UltimasDelLog);
  Check('U10 sin [Server] DelphiUpdate: ningun update (ni en delphi_workspace ni en delphi_installs) y el log dice que no hay ninguno declarado',
    Ws.Algo and not Ws.Trae('delphiUpdateRequested') and not Ws.Trae('delphiUpdate') and not Ins.Trae('requestedUpdate') and
    Lleva(SL_DISC_UPDATE_SIN_DECLARAR), Copy(Ws.Txt, 1, 300));
  var Update := UpdateDelRegistro(Nueva);
  Check(Format('U8 el registro de esta maquina dice el update de la %s (si no, U8 no mide nada): %s', [Nueva, Repr(Update)]), Update <> '', Update);
  Check('U8 ...y es una pista: sale tal cual en delphi_installs (installedUpdate) y NO en delphi_workspace', (Update <> '') and
    (NuevaI['installedUpdate'].Txt = Update) and not Ws.Txt.Contains(Update), Copy(Ws.Txt, 1, 300));
  Check('U8 ...y en el log de arranque, en la linea de su instalacion y en la de "uses"', (Update <> '') and LineaDe(NuevaI, Nueva).Contains(', ' +
    Update + '  ->') and Lleva(LineaDe(NuevaI, Nueva)) and Usa.Contains(Update) and Lleva(Usa), UltimasDelLog);
  Apaga;
  // U3
  Lanza(Exe1, 'sin-clave-2');
  Check('U3 segundo arranque: la clave ya escrita no se escribe otra vez, y el log dice la misma linea "pinned by"', (ElWorkspace['activeDelphi'].Txt =
    Nueva) and Lleva(Usa) and not Lleva(Format(SL_DISC_ESCRITA_FMT, [Nueva])), UltimasDelLog);
  Check('U3 ...el ini no se toca', IniDe(Exe1) = Escrito, Copy(IniDe(Exe1), 1, 300));
  Apaga;
end;

procedure TUnDelphi.MideLoQueNoSeLee;
begin
  // U2 [Workspace.Op] DelphiVersion= (se leia hasta la 1.13): ya no se lee y el log lo avisa; y quien lo tenia queria una version, asi que la mas nueva
  // NO se fija en [Server] por el (David, 6-oct-2026)
  var Ini2 := IniBytes(nil, ['DelphiVersion=99.0']);
  var Exe2 := Monta('ws-con-version', Ini2);
  Lanza(Exe2, 'ws-con-version');
  Check('U2 [Workspace] DelphiVersion= ya no se lee: el log lo avisa', (C <> nil) and Lleva(Format(SL_GUARD_DELPHIVERSION_EN_WORKSPACE_FMT, ['Op'])),
    UltimasDelLog);
  Check('U2 ...y la mas nueva NO se fija en [Server] (el ini no se toca), y el log dice por que', (IniDe(Exe2) = Ini2) and
    ElLog.Contains(Format(SF_GUARD_WS_DELPHIVERSION_NO_ESCRIBE_FMT, ['Op'])), Cola(ElLog, 400));
  Apaga;
  // U2b las claves RETIRADAS no hacian nada y nadie lo decia (11.1 de la 1.18.0): AllowDesktopControl (la tool local, 1.0.16) y AllowRun (delphi_run,
  // 1.1.1). El log lo avisa, como U2. (La seccion [Security] no: desde la 0.98 "ni autentica, ni avisa, ni existe", test_round24 A4b)
  Lanza(Monta('ws-retiradas', IniBytes(nil, ['AllowDesktopControl=1', 'AllowRun=1'])), 'ws-retiradas');
  Check('U2b las claves retiradas de un workspace las avisa el log, con la version que las quito', (C <> nil) and
    Lleva(Format(SL_GUARD_CLAVE_RETIRADA_FMT, ['Workspace.Op', 'AllowDesktopControl', '1.0.16'])) and
    Lleva(Format(SL_GUARD_CLAVE_RETIRADA_FMT, ['Workspace.Op', 'AllowRun', '1.1.1'])), UltimasDelLog);
  Apaga;
  // U2c B10 de cierre-final-1-29-1: lo que el ini trae y el servidor no lee no hacia nada y nadie lo decia (en produccion, [Server]
  // MessagesRetentionDays, retirada en la 1.3, seguia alli el 10-nov-2026). El lector apunta lo que pregunta (TIniQueApunta) y el log avisa del resto:
  // una seccion que no lee nadie, con sus claves, o una clave de una que si se lee. Lo que se lee no se avisa: Port, Token, Roots, AllowTests, las
  // retiradas de U2b (con su aviso propio) ni una seccion de workspace mal escrita (tambien con el suyo)
  Lanza(Monta('ini-no-se-lee', IniBytes(['MessagesRetentionDays=30', 'EngineIdleMinutes=30'], ['AllowRemoteRn=1', 'AllowTests=1', 'AllowRun=1', '',
    '[Servre]', 'Port=1', 'Host=x', '', '[WorkspaceX]', 'Token=y'])), 'ini-no-se-lee');
  var Suyos: TArray<string> := nil;
  for var L in Mensajes do
    if TRegEx.IsMatch(L, '\A(?:' + PatronDeFormato(SL_GUARD_CLAVE_NO_SE_LEE_FMT) + '|' + PatronDeFormato(SL_GUARD_SECCION_NO_SE_LEE_FMT) + ')\z') then
      Suyos := Suyos + [L];
  var Esperados: TArray<string> := [Format(SL_GUARD_CLAVE_NO_SE_LEE_FMT, ['Server', 'MessagesRetentionDays']),
    Format(SL_GUARD_CLAVE_NO_SE_LEE_FMT, ['Workspace.Op', 'AllowRemoteRn']), Format(SL_GUARD_SECCION_NO_SE_LEE_FMT, ['Servre', 2])];
  Check('U2c lo que el servidor no lee lo avisa el log: una clave retirada de [Server], una mal escrita de un workspace y una seccion entera con sus ' +
    'claves', (C <> nil) and Lleva(Esperados[0]) and Lleva(Esperados[1]) and Lleva(Esperados[2]), UltimasDelLog);
  Check('U2c ...y NADA de lo que si lee (ni las retiradas ni el workspace mal escrito, que tienen su aviso): los avisos son esos tres',
    Iguales(Ordena(Suyos), Ordena(Esperados)), Junta(Suyos));
  Apaga;
end;

procedure TUnDelphi.MideFijada;
begin
  // U4, y U9 en el mismo arranque: un update DECLARADO que no es el de esta maquina
  var Update := UpdateDelRegistro(Nueva);
  var Declarado := IfThen(Update.EndsWith('Update 1'), '13.2', '13.1');
  var Entera := Nueva.Split(['.'])[0];
  var Ini4 := IniBytes(['DelphiVersion=' + Entera, 'DelphiUpdate=' + Declarado]);
  var Exe4 := Monta('fijada', Ini4);
  Lanza(Exe4, 'fijada');
  Exige(C <> nil, 'el servidor con la version fijada no arranco: ' + UltimasDelLog);
  var Ws := ElWorkspace;
  var Ins := TJson.De(C.Call('delphi_installs', []));
  Check(Format('U4 [Server] DelphiVersion=%s: activa y pedida la %s', [Entera, Nueva]), (Ws['activeDelphi'].Txt = Nueva) and
    (Ws['delphiVersionRequested'].Txt = Nueva) and (Ins['activeForLsp'].Txt = Nueva) and (Ins['requested'].Txt = Nueva), Copy(Ws.Txt, 1, 300));
  Check('U4 ...el ini no se toca', IniDe(Exe4) = Ini4, Copy(IniDe(Exe4), 1, 300));
  Check(Format('U9 [Server] DelphiUpdate=%s, declarado (el instalador de aqui dice %s): sale tal cual en delphi_workspace (delphiUpdateRequested) y ' +
    'delphi_installs (requestedUpdate)', [Declarado, Repr(Update)]), (Ws['delphiUpdateRequested'].Txt = Declarado) and not Ws.Trae('delphiUpdate') and
    (Ins['requestedUpdate'].Txt = Declarado), Copy(Ws.Txt, 1, 300));
  Check('U9 ...y el log lo dice, sin el "ninguno declarado"', Lleva(Format(SL_DISC_UPDATE_DECLARADO_FMT, [Declarado])) and
    not Lleva(SL_DISC_UPDATE_SIN_DECLARAR), UltimasDelLog);
  // U9b (11-dic-2026, dirigido de la 1.33 con qwen3.8-flash-next por Hermes): el recorte de las descripciones quito requested y requestedUpdate de la de
  // delphi_installs y el agente no supo que era "requested" ni encontro requestedUpdate. Cada campo de la respuesta (fuera de total e installs, que se
  // explican solos) lo nombra la descripcion que sirve tools/list, como palabra entera: requested no vale por estar dentro de requestedUpdate
  var Desc := '';
  for var T in TJson.De(C.Entera('tools/list'))['result']['tools'].Lista do
    if T['name'].Txt = 'delphi_installs' then
      Desc := T['description'].Txt;
  var Campos: TArray<string> := nil;
  var SinNombrar := '';
  for var K in Ordena(Ins.Textos) do
    if not MatchStr(K, ['ok', 'total', 'installs']) then
    begin
      Campos := Campos + [K];
      if not TRegEx.IsMatch(Desc, '\b' + TRegEx.Escape(K) + '\b') then
        SinNombrar := SinNombrar + K + ' ';
    end;
  Check(Format('U9b la descripcion de delphi_installs nombra cada campo de su respuesta (%s)', [string.Join(', ', Campos)]), (Desc <> '') and
    MatchStr('requestedUpdate', Campos) and (SinNombrar = ''), SinNombrar + ' | ' + Copy(Desc, 1, 400));
  // el control de U1: tocado el ini con el servidor en marcha, SYS-001 SI sale
  var SinTocar := ElWorkspace['server'];
  Agrega(ExtractFilePath(Exe4) + 'settings.ini', '; tocado con el servidor en marcha'#13#10);
  var Tocado := ElWorkspace['server'];
  Check('U1 (control) el aviso SYS-001 funciona: sin tocar el ini no sale; tocado con el servidor en marcha, si', SinTocar.Algo and
    not SinTocar.Trae('settingsChangedNote') and Es(Tocado['settingsChangedNote'].Txt, SN_SERVER_INI_CHANGED_FMT), Copy(Tocado.Txt, 1, 400));
  Apaga;
  // U13
  for var N := 0 to 1 do
  begin
    var Forma := (if N = 0 then Nueva.Replace('.', ',') else Nueva + '0');
    var Ini13 := IniBytes(['DelphiVersion=' + Forma]);
    var Exe13 := Monta('forma' + N.ToString, Ini13);
    Lanza(Exe13, 'forma' + N.ToString);
    Ws := ElWorkspace;
    Check(Format('U13 [Server] DelphiVersion=%s: arranca y es la %s', [Forma, Nueva]), (Ws['activeDelphi'].Txt = Nueva) and
      (Ws['delphiVersionRequested'].Txt = Nueva), Copy(Ws.Txt, 1, 300) + UltimasDelLog);
    Check(Format('U13 ...el ini no se toca (%s)', [Forma]), IniDe(Exe13) = Ini13, Copy(IniDe(Exe13), 1, 200));
    Apaga;
  end;
  // U5
  var Usables := '';
  for var I in ConLsp do
    Usables := Usables + IfThen(Usables <> '', '; ') + Format(SF_DISC_USABLE_FMT, [NombreConVersion(I), I['version'].Txt]);
  var Ini5 := IniBytes(['DelphiVersion=' + NoEsta]);
  var Exe5 := Monta('no-esta', Ini5);
  Lanza(Exe5, 'no-esta');
  Check(Format('U5 [Server] DelphiVersion=%s, que no esta: NO arranca - no escucha y sale con 1', [NoEsta]), (C = nil) and (Salio = 1), Format('rc=%d',
    [Salio]));
  Check('U5 ...y dice por que y que claves sirven aqui', ElLog.Contains(Format(SE_DISC_FIJADA_NO_ESTA_FMT, [NoEsta, Usables])), Cola(ElLog, 600));
  Check('U5 ...el ini no se toca', IniDe(Exe5) = Ini5, Copy(IniDe(Exe5), 1, 300));
  Apaga;
end;

procedure TUnDelphi.NoArranca(const ANombre, AIni, AEtiqueta, AQue: string; const ATrozos: TArray<string>);
begin
  var Suyo := Monta(ANombre, AIni);
  Lanza(Suyo, ANombre);
  Check(AEtiqueta + ' ' + AQue, (C = nil) and (Salio = 1) and TraeTodas(ElLog, ATrozos), Format('rc=%d %s', [Salio, Cola(ElLog, 300)]));
  Check(AEtiqueta + IfThen(ANombre.StartsWith('utf32'), ' ...el ini en ' + ANombre.Substring(0, 5) + '-' + ANombre.Substring(5) + ' no se toca',
    ' ...el ini no se toca'), IniDe(Suyo) = AIni, Repr(Copy(IniDe(Suyo), 1, 120)));
  Apaga;
end;

procedure TUnDelphi.MideCodificaciones;
begin
  // U11 el BOM de UTF-8 delante de [Server]: la API de los ini de Windows (la nuestra y la que lee el Port) no ve esa cabecera y pierde la seccion
  // (medido el 6-oct-2026: Port y BindIP perdidos, el servidor en el 3000 y en todas las interfaces). Lanza fija el puerto y la IP por fuera, asi que ni
  // sin el arreglo se abre nada a la red
  var Ini11 := BOM + AUtf8('[Server]'#13#10#13#10'[Workspace.Op]'#13#10'Token=' + TOKEN + #13#10'Roots=' + Jaula + #13#10);
  var Exe11 := Monta('bom', Ini11);
  Lanza(Exe11, 'bom');
  Check('U11 settings.ini con BOM delante de [Server]: NO arranca - no escucha y sale con 1', (C = nil) and (Salio = 1), Format('rc=%d', [Salio]));
  Check('U11 ...y dice por que, en que linea (la 1) y como arreglarlo', TraeTodas(ElLog, TrozosDeFormato(SE_GUARD_INI_BOM_FMT)) and
    ElLog.Contains(TrozoDeFormato(SE_GUARD_INI_BOM_FMT, 1, ['1'])), Cola(ElLog, 600));
  Check('U11 ...el ini no se toca', IniDe(Exe11) = Ini11, Repr(Copy(IniDe(Exe11), 1, 200)));
  Apaga;
  // con un comentario delante el BOM se queda en el comentario: arranca, y la clave entra en SU [Server], no en uno nuevo al final
  var Ini11b := BOM + IniBytes(nil);
  var Exe11b := Monta('bom-comentario', Ini11b);
  Lanza(Exe11b, 'bom-comentario');
  Check('U11b con BOM y un comentario delante: arranca y escribe la clave en su [Server], el resto byte a byte', (C <> nil) and
    (SinUna(IniDe(Exe11b), Linea) = Ini11b) and EnServer(IniDe(Exe11b), Linea), Repr(Copy(IniDe(Exe11b), 1, 300)));
  Apaga;
  // y a MITAD del fichero (un trozo pegado de otro con BOM): la seccion que sigue se pierde igual; no arranca y dice en que linea
  var Ini11c := IniBytes(nil).Replace('[Workspace.Op]', BOM + '[Workspace.Op]');
  var N := Veces(#10, Ini11c.Substring(0, Ini11c.IndexOf(BOM))) + 1;
  NoArranca('bom-medio', Ini11c, 'U11c', Format('un BOM a MITAD del fichero, delante de [Workspace.Op]: NO arranca y dice la linea (%d)', [N]),
    [TrozoDeFormato(SE_GUARD_INI_BOM_FMT, 1, [N.ToString])]);
  // 9.2 de la 1.18.0: un settings.ini en UTF-16 BIG endian (FE FF): la API de los ini de Windows no lo lee, no veia ninguna seccion y se arrancaba sin
  // ellas, callado. Ahora no arranca y dice por que
  var Partes := TrozosDeFormato(SE_GUARD_INI_CODIFICACION_FMT);
  var ElTexto := DeUtf8(IniBytes(nil));
  var En16 := Codifica(ElTexto, 'utf-16-le');
  NoArranca('utf16be', #$FE#$FF + Codifica(ElTexto, 'utf-16-be'), 'U11d', 'settings.ini en UTF-16 big endian: NO arranca, y dice por que y como guardarlo', Partes +
    ['utf16-be']);
  // U11h (9-oct-2026): ...ni en UTF-32, LE ni BE - medido con GetPrivateProfileStringW: no ve ninguna seccion. El BOM de UTF-32 LE empieza como el de
  // UTF-16 LE (FF FE 00 00) y pasaba por bueno
  NoArranca('utf32le', #$FF#$FE#0#0 + Codifica(ElTexto, 'utf-32-le'), 'U11h', 'settings.ini en utf32-le: NO arranca, y dice por que (utf32-le) y como guardarlo', Partes +
    ['utf32-le']);
  NoArranca('utf32be', #0#0#$FE#$FF + Codifica(ElTexto, 'utf-32-be'), 'U11h', 'settings.ini en utf32-be: NO arranca, y dice por que (utf32-be) y como guardarlo',
    Partes + ['utf32-be']);
  // ...y su control (revisor del 9.2): en UTF-16 LITTLE endian con su BOM, lo que el mensaje recomienda, arranca y la clave entra en su [Server], en LE;
  // el resto, byte a byte
  var Ini11e := #$FF#$FE + En16;
  var Exe11e := Monta('utf16le', Ini11e);
  Lanza(Exe11e, 'utf16le');
  var Escrito := IniDe(Exe11e);
  Check('U11e en UTF-16 little endian (FF FE): arranca y escribe la clave en LE dentro de su [Server], el resto byte a byte', (C <> nil) and
    Escrito.StartsWith(#$FF#$FE) and (SinUna(Escrito, Codifica(Linea, 'utf-16-le')) = Ini11e) and EnServer(DeUtf16(Escrito.Substring(2)), Linea),
    Repr(Copy(Escrito, 1, 200)));
  Apaga;
end;

{ El settings.ini, abierto por otro. }
procedure TUnDelphi.MideIniAjeno;
begin
  // U11f (David, 9-oct-2026: cerrado y nunca callado): un settings.ini que esta y no se puede leer - abierto en EXCLUSIVA por otro proceso, sin compartir
  // ni la lectura - se leia callado con lo que diera la API de los ini (nada). Ahora no se lee nada de el, y lo dicen el log de arranque y
  // delphi_workspace (en el modo local, el unico que entra sin sus tokens)
  var Ini11f := IniBytes(nil);
  var Exe11f := Monta('ini-bloqueado', Ini11f);
  var Suya := ExtractFileDir(Exe11f);
  var Partes := LosQue(TrozosDeFormato(SL_GUARD_INI_SIN_LEER_FMT), function(const P: string): Boolean
    begin
      Result := P.Trim <> '';
    end);
  var Cogido_ := Cogido(Suya + '\settings.ini');
  try
    Check('U11f preparado: el ini abierto en exclusiva (nadie mas lo lee)', Cogido_ <> nil);
    Lanza(Exe11f, 'ini-bloqueado');
    var ElTexto := ElLog;
    Check('U11f un settings.ini que no se puede leer: arranca y el log de arranque lo dice', (C <> nil) and TraeTodas(ElTexto, Partes), Cola(ElTexto,
      500));
    Apaga;
    var U11f := Jaula + '\U11f.pas';
    EscribeCrudo(U11f, 'unit U11f;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
    var S: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Jaula], 120, Suya, Exe11f, 'ini-bloqueado');
    var Srv11f := TJson.De(S.Call('delphi_workspace', []))['server'];
    var R := S.Call('delphi_read', ['path', U11f]);
    Cierra(S);
    // sin token, el ini sin leer no cierra nada: el modo local es del entorno de quien lanza (delphi_workspace contesta igual cerrado, asi que se mide
    // LEYENDO; revisor propio, 9-oct-2026)
    Check('U11f ...un stdio SIN token sigue en su modo local: lee lo de DELPHI_MCP_ROOTS', not Fallo(R) and R.Contains('unit U11f;'), Copy(R, 1, 300));
    Check('U11f ...y delphi_workspace tambien (server.settingsUnreadable, con el motivo del sistema)', TraeTodas(Srv11f['settingsUnreadable'].Txt, Partes),
      Copy(Srv11f.Txt, 1, 400));
    Check('U11f ...sin decir que el ini se toco despues de arrancar (no settingsChangedNote: no lo esta)', Srv11f.Algo and
      not Srv11f.Trae('settingsChangedNote'), Copy(Srv11f.Txt, 1, 400));
    var Pne := LosQue(TrozosDeFormato(SL_DISC_NO_ESCRITA_FMT), function(const P: string): Boolean
      begin
        Result := Length(P.Trim) > 10;
      end);
    Check('U11f ...ni que le falta [Server] DelphiVersion (no se sabe: no se ha leido)', (Pne <> nil) and not TraeAlguna(ElTexto, Pne), Cola(ElTexto,
      400));
    // un cliente stdio lanzado con un token (o token o nada): el workspace de ese token puede estar en el ini que no se lee - cerrado, y no el modo local
    // de confianza (revisor propio, 9-oct-2026)
    S := Arranca(['DELPHI_MCP_ROOTS=' + Jaula, 'DELPHI_MCP_TOKEN=' + TOKEN], 120, Suya, Exe11f, 'ini-bloqueado-token');
    R := S.Call('delphi_read', ['path', U11f]);
    Cierra(S);
    // (con SU motivo: otros cierres dan el mismo GUARD-030)
    Check('U11f ...y un stdio lanzado con un token no entra en el modo local: no admite nada (GUARD-030)', Es(R, SR_LOCAL_CERRADO_FMT) and
      R.Contains(SF_CIERRE_INI_SIN_LEER), Copy(R, 1, 300));
  finally
    Cogido_.Free;
  end;
  // (una GUARDA: con el ini en exclusiva tampoco se podria escribir)
  Check('U11f ...y el ini no se toca (ni la clave de DelphiVersion)', IniDe(Exe11f) = Ini11f, Copy(IniDe(Exe11f), 1, 120));
  // U11g: el ini abierto por OTRO con acceso de borrado y compartiendo todo (lectura, escritura y borrado): la API de los ini lo lee, y la lectura de sus
  // bytes tambien - sin FILE_SHARE_DELETE fallaba con un error 32 y el servidor arrancaba cerrado por un ini legible (revisor propio, 9-oct-2026)
  var Exe11g := Monta('ini-compartido', IniBytes(nil));
  var H := CreateFile(PChar(ExtractFilePath(Exe11g) + 'settings.ini'), GENERIC_READ or $00010000 {DELETE}, FILE_SHARE_READ or FILE_SHARE_WRITE or
    FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);
  try
    Check('U11g preparado: el ini abierto por otro con acceso de borrado, compartido del todo', H <> INVALID_HANDLE_VALUE);
    Lanza(Exe11g, 'ini-compartido');
    var Suyo := ElWorkspace['server'];
    Check('U11g ...se lee: ni la nota del ini sin leer, y el token del ini entra (delphi_workspace contesta)', (C <> nil) and not TraeAlguna(ElLog,
      Partes) and Suyo.Algo and not Suyo.Trae('settingsUnreadable'), Cola(ElLog, 300) + Copy(Suyo.Txt, 1, 200));
    Apaga;
  finally
    CloseHandle(H);
  end;
end;

procedure TUnDelphi.MideLoDemas;
begin
  // U12 [Server] dos veces: Windows lee el primero, y la version del operador puede estar en el segundo; escribir la clave la taparia para siempre.
  // Arranca, NO escribe, y el log dice por que (revision del 6-oct-2026)
  var Ini12 := IniBytes(nil) + '[Server]'#13#10'DelphiVersion=' + Nueva + #13#10;
  var Exe12 := Monta('server-doble', Ini12);
  Lanza(Exe12, 'server-doble');
  Check('U12 [Server] dos veces: arranca, NO escribe la clave y el log dice por que', (C <> nil) and (IniDe(Exe12) = Ini12) and
    ElLog.Contains(SF_GUARD_SERVER_DOBLE_NO_ESCRIBE), Cola(ElLog, 400));
  Apaga;
  // U6, y U10 en el mismo arranque: un DelphiUpdate con otra forma. SIN clave en el ini: con ella el ini ganaba igual y el check no veia que la variable
  // volviese como respaldo (revision del 6-oct-2026)
  var Exe6 := Monta('entorno', IniBytes(['DelphiUpdate=13,2']));
  Lanza(Exe6, 'entorno', ['DELPHI_MCP_DELPHI_VERSION=' + NoEsta]);
  var Ws := ElWorkspace;
  Check('U6 DELPHI_MCP_DELPHI_VERSION ya no existe: con una que no esta en el entorno y SIN clave, arranca con la mas moderna y escribe ESA',
    (Ws['activeDelphi'].Txt = Nueva) and (Ws['delphiVersionRequested'].Txt = Nueva) and EnServer(IniDe(Exe6), Linea), Copy(Ws.Txt, 1, 300));
  Check('U10 [Server] DelphiUpdate=13,2 (no es numero.numero): el log lo avisa y se ignora, como si no estuviera',
    Lleva(Format(SL_GUARD_DELPHIUPDATE_MAL_FMT, ['13,2'])) and not Ws.Trae('delphiUpdateRequested') and Lleva(SL_DISC_UPDATE_SIN_DECLARAR),
    UltimasDelLog);
  Apaga;
  // U7
  var Exe7 := CopiaExe(Base + '\sin-ini', []);
  var Alli := ExtractFileDir(Exe7);
  Exige(not Existe(Alli + '\settings.ini'), 'la carpeta nueva ya trae un settings.ini');
  var S: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Jaula], 120, Alli, Exe7, 'un-delphi');
  Ws := TJson.De(S.Call('delphi_workspace', []));
  Cierra(S);
  Check(Format('U7 sin settings.ini (modo local, stdio): %s, y NO crea un ini', [Cuales]), (Ws['activeDelphi'].Txt = Nueva) and
    not Existe(Alli + '\settings.ini'), Copy(Ws.Txt, 1, 300));
end;

initialization
  Apunta('un_delphi', 'un servidor, un Delphi', TUnDelphi);

end.
