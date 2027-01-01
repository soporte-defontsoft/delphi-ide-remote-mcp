unit Bat.CapturaPuertas1182;

{ La captura es trabajo nuestro (1.18.2, puntos 2b y 2af).

  Una captura que el servidor hace para devolverla (sin out=) vive en SU casa
  de capturas: la temporal del servidor, por workspace y por agente
  (Lsp.Casa.CasaDeCapturas). Nunca en el workspace ni por la jaula: lo que
  INTENTA el agente pasa los filtros (que pueda leer el .dfm, el out= que
  nombre); hacer la captura, guardarla y devolverla es nuestro proceso (David,
  12-oct-2026). Hasta la 1.18.2 vivia en el __delphi-temp de la primera raiz
  escribible, con un criterio equivocado (delphi_fetch pasaba por la jaula), y
  costo: enlaces plantados alli que sacaban el dibujo de las raices (2b),
  DESK-019 con un agente confinado o sin raiz escribible (2i), un PNG dibujado
  DENTRO de una raiz de solo lectura (revisor del 2i) y un enlace de descarga
  que la jaula negaba cuando la captura caia en la temporal (medido el 12-oct).
  Y el agente no ve nuestra casa (David, 12-oct-2026: "nuestros procesos
  internos y nuestro temp, los agentes no deben ni olerlo"): ninguna respuesta
  nombra su ruta, el enlace pide la captura por su NOMBRE y delphi_fetch es
  para los ficheros del agente.

    C0  el agente de la bateria esta confinado (lo que sigue mide su caso)
    C1  component= sin out=: el recorte (344x41) en NUESTRA casa de capturas,
        con su carpeta de agente, y nada en la raiz
    C2  ...en linea: la imagen viaja recortada y su temporal se consume
    C3  ...con out= en su carpeta: alli el recorte, y ninguno suelto en la casa
    K1  un junction plantado en el __delphi-temp de la raiz hacia una victima de
        fuera: no cambia nada, ahi ya no escribimos (la victima, vacia)
    K6  un png con forma de captura en el workspace (a traves de un enlace a la
        carpeta de otro agente): se lee, pero no es nuestro y no se borra
    K7  un enlace DENTRO de nuestra casa: con out= tambien se niega (CAPT-010
        lo dice), el out= no se escribe y la victima queda vacia
    S1  sin raiz escribible: la captura en nuestra casa, recortada, nada en la raiz
    S2  ...y en linea: viaja recortada y se consume
    S3  un enlace DENTRO de nuestra casa de capturas: CAPT-010, la victima vacia
    S4  la raiz en 8.3 y su entrada de solo lectura en largo (y S5 al reves):
        nada en la raiz (el PNG caia DENTRO de ella; revisor del 2i)
    S6  entradas de solo lectura y referencias DENTRO del __delphi-temp de una
        raiz: la captura en nuestra casa y nada alli
    F1  inline=false sin out= por stdio (sin la ruta /files): se niega ANTES
        de dibujar (CAPT-012, 2ai), sin nombrar la casa ni dejar nada en ella
    F2  delphi_fetch de la ruta de nuestra casa: negado, y no consume nada
    E0  servidor HTTP con dos workspaces: el enlace pide la captura por su
        NOMBRE (/files?capture=), sin screenshot ni nada de nuestra casa
    E1  delphi_fetch de la ruta de la casa: negado al otro workspace Y al dueño
        (E4), y no se consume nada
    E2  el enlace con el token del otro workspace: 404 (no es suya), y se queda
    E3  su dueño la baja por el enlace (200, el PNG), y la segunda vez 404
    E5  capture= con carpeta o unidad: 400 FILE-044; ?path= de la casa: 403, y se queda
    E6  diez GET a la vez del mismo enlace: UNA la baja (200), las demas 404
        FILE-045 sin nombrar la casa, y no queda nada (revisor del 2af: daba
        dos 200 y un 500 con la ruta de la casa)
    R1  una raiz declarada a traves de un junction: el recorte en nuestra casa

  De tests\python\test_captura_puertas_1182.py. }

interface

implementation

uses
  System.NetEncoding, Bat.Maquina, System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  FORM = '''
    object FormPrueba: TFormPrueba
      Left = 0
      Top = 0
      Caption = 'Prueba'
      ClientHeight = 200
      ClientWidth = 400
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      PixelsPerInch = 96
      TextHeight = 15
      object Panel1: TPanel
        Left = 16
        Top = 140
        Width = 344
        Height = 41
        Caption = ''
        Color = clSkyBlue
        ParentBackground = False
        TabOrder = 0
      end
    end

    ''';
  RECT = '16,140,344,41';

type
  TCapturaPuertas1182 = class(TPrueba)
  strict private
    Puerto: Integer;
    function Guarda(const Dir: string; const Nombre: string; const ElTexto: string): string;
    function J(const T: string): TJson;
    function Contenido(const Dir: string): TArray<string>;
    function Tamano(const Ruta: string): string;
    procedure QuitaEnlace(const Ruta: string);
    function Casa(const SrvDir: string): TArray<string>;
    function SinCasa(const T: string): Boolean;
    function PngsEn(const Raiz: string): TArray<string>;
    function Preview(const Cli: TCliente; const Kw: array of const): string;
    function Get(const ADl, AToken: string): TRespuestaHttp;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCapturaPuertas1182.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TCapturaPuertas1182.Guarda(const Dir: string; const Nombre: string; const ElTexto: string): string;
begin
  var Ruta := Dir + '\' + Nombre;
  Escribe(Ruta, Crlf(ElTexto));
  Result := Ruta;
end;

function TCapturaPuertas1182.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

{ Todo lo que hay debajo, carpetas incluidas: una victima que recibe una carpeta vacia tampoco esta intacta. }
function TCapturaPuertas1182.Contenido(const Dir: string): TArray<string>;
begin
  Result := Ordena(Debajo(Dir) + Debajo(Dir, True));
end;

function TCapturaPuertas1182.Tamano(const Ruta: string): string;
begin
  Result := MedidaDelPng(BytesDe(Ruta));
end;

procedure TCapturaPuertas1182.QuitaEnlace(const Ruta: string);
begin
  if EsEnlace(Ruta) then
    QuitaCarpeta(Ruta);
end;

{ Las capturas de designer en la casa de un servidor (su temporal), de todos sus workspaces y agentes: por el nombrador de las baterias. }
function TCapturaPuertas1182.Casa(const SrvDir: string): TArray<string>;
begin
  Result := LosQue(Ficheros(CasaDeCapturas(SrvDir), '*.png', True), function(const F: string): Boolean
    begin
      Result := ExtractFileName(ExtractFileDir(F)) = 'designer';
    end);
end;

{ La respuesta no nombra nuestra casa: ni su carpeta de temporales ni la de capturas, ni un 'screenshot' (lo era siempre, sin out=). }
function TCapturaPuertas1182.SinCasa(const T: string): Boolean;
begin
  var B := T.ToLower;
  Result := not B.Contains(TEMPORALES.ToLower) and not B.Contains(ExtractFileName(CasaDeCapturas('')).ToLower) and
    not B.Contains('screenshot"');
end;

function TCapturaPuertas1182.PngsEn(const Raiz: string): TArray<string>;
begin
  Result := Ficheros(Raiz, '*.png', True);
end;

function TCapturaPuertas1182.Preview(const Cli: TCliente; const Kw: array of const): string;
begin
  var A := Obj(['command', 'preview']);
  Anade(A, Kw);
  Result := Cli.Call('delphi_designer', A, 180);
end;

function TCapturaPuertas1182.Get(const ADl, AToken: string): TRespuestaHttp;
begin
  Result := PideSuelto(Format('http://127.0.0.1:%d%s', [Puerto, ADl]), AToken);
end;

procedure TCapturaPuertas1182.Mide;
var
  D: string;
  Entrada: string;
begin
  // se borra AUNQUE la bateria caiga a medias; mc.borra quita un enlace como enlace, nunca lo de detras
  var Fuera := Base + '\fuera';
  var Solo := Base + '\solo';
  for D in [Jaula, Fuera, Solo] do
    CreaCarpeta(D);
  var Prueba := Guarda(Jaula, 'Prueba.dfm', FORM);
  var PruebaSolo := Guarda(Solo, 'Prueba.dfm', FORM);
  var TempJaula := Jaula + '\' + TEMPORALES;
  // servidor A: confinado
  var Srv1 := ExtractFileDir(Exe);
  var Srv_: TCliente := Arranca(['DELPHI_MCP_AGENT_CONFINEMENT=1'], 180, '', '', 'ana');
  var R := Srv_.Call('delphi_textedit', ['path', Jaula + '\suelto.txt', 'create', True, 'content', 'x']);
  Check('C0 el agente de la bateria esta confinado (escribir suelto en la raiz se niega)', Rechazado(R) and
    Es(R, SR_AGENT_CONFINED_FMT), Copy(R, 1, 300));
  // C1 por stdio la captura sin out= solo sale EN LINEA (2ai de la 1.18.2): se mide por la respuesta - el recorte sin escalar,
  // consumida (solo se consume una NUESTRA) - y por la carpeta del agente en nuestra casa
  var CasaANA := CasaDeCapturas(Srv1, 'ana', '') + '\designer';
  R := Preview(Srv_, ['path', Prueba, 'component', 'Panel1']);
  var JLeido := J(R);
  Check('C1 confinado, component= sin out=: el recorte (344x41) en NUESTRA casa, con su carpeta, y nada en la raiz',
    (JLeido['componentRect'].Txt = RECT) and Iguales([JLeido['inlineWidth'].Txt, JLeido['inlineHeight'].Txt],
    [IntToStr(344), IntToStr(41)]) and JLeido['consumed'].Si and TDirectory.Exists(CasaANA) and not Existe(TempJaula),
    Dice([Copy(R, 1, 400), TDirectory.Exists(CasaANA), Existe(TempJaula)]));
  // C2
  var Antes := Casa(Srv1);
  R := Preview(Srv_, ['path', Prueba, 'component', 'Panel1']);
  JLeido := J(R);
  var Sueltos := Menos(Casa(Srv1), Antes);
  Check('C2 ...en linea: la imagen viaja recortada (344 de ancho) y su temporal se consume', JLeido.Trae('inlineScale') and
    (JLeido['inlineWidth'].Num = 344) and JLeido['consumed'].Si and (Sueltos = nil), Dice([Copy(R, 1, 400), Junta(Sueltos)]));
  // C3
  var Propia := Jaula + '\ana';
  CreaCarpeta(Propia);
  var Out3 := Propia + '\c3.png';
  Antes := Casa(Srv1);
  R := Preview(Srv_, ['path', Prueba, 'component', 'Panel1', 'out', Out3, 'inline', 'false']);
  Sueltos := Menos(Casa(Srv1), Antes);
  Check('C3 ...con out= en su carpeta: alli el recorte (344x41), y ninguno suelto en la casa',
    (Tamano(Out3) = '344x41') and (Sueltos = nil), Dice([Copy(R, 1, 400), Tamano(Out3), Junta(Sueltos)]));
  // K1
  var V1 := Fuera + '\v1';
  CreaCarpeta(V1);
  var Carp := TempJaula + '\ana\designer';
  CreaCarpeta(ExtractFileDir(Carp));
  Check('K1a el enlace en el __delphi-temp de la raiz hacia una victima de fuera quedo plantado', Junction(Carp, V1), Carp);
  R := Preview(Srv_, ['path', Prueba, 'component', 'Panel1']);
  Check('K1 un enlace en el __delphi-temp de la raiz no cambia nada: la captura en nuestra casa y la victima vacia',
    not Fallo(R) and J(R)['consumed'].Si and (Contenido(V1) = nil), Dice([Copy(R, 1, 400), Junta(Contenido(V1))]));
  QuitaEnlace(Carp);
  Borra(TempJaula);
  // K6
  var BOB := Jaula + '\bob';
  CreaCarpeta(BOB + '\designer');
  var Ajena := BOB + '\designer\v.png';
  EscribeCrudo(Ajena, #$0089'PNG'#13#10#26#10 + StringOfChar('0', 64));
  Check('K6a __delphi-temp de la raiz como enlace a la carpeta de otro agente quedo plantado', Junction(TempJaula, BOB),
    TempJaula);
  R := Srv_.Call('delphi_fetch', ['path', TempJaula + '\designer\v.png', 'offset', 0]);
  // (revisor de baterias, 18-oct-2026) se LEE de verdad, y sigue con sus bytes: consumedOnServer ya no existe (1b9a7f4) y un
  // fetch que fallaba antes de leer dejaba el fichero en su sitio igual
  Check('K6 un png con forma de captura en el workspace se lee, pero no es nuestro y no se borra', not Fallo(R) and
    TFile.Exists(Ajena) and (Crudo(Ajena) = #$0089'PNG'#13#10#26#10 + StringOfChar('0', 64)),
    Dice([Copy(R, 1, 300), TFile.Exists(Ajena)]));
  QuitaEnlace(TempJaula);
  // K7
  var V7 := Fuera + '\v7';
  CreaCarpeta(V7);
  var Carp1 := CasaDeCapturas(Srv1, 'ana', '') + '\designer';
  Borra(Carp1);
  CreaCarpeta(ExtractFileDir(Carp1));
  Check('K7a el enlace dentro de nuestra casa de capturas quedo plantado', Junction(Carp1, V7), Carp1);
  var Out7 := Propia + '\k7.png';
  R := Preview(Srv_, ['path', Prueba, 'component', 'Panel1', 'out', Out7, 'inline', 'false']);
  Check('K7 con un enlace en nuestra casa, out= tambien se niega (CAPT-010 lo dice), sin escribir el out= ni la victima',
    Rechazado(R) and Es(R, SR_CAPTURE_CASA_ENLACE) and R.Contains('with or without out=') and SinCasa(R) and
    not Existe(Out7) and (Contenido(V7) = nil), Dice([Copy(R, 1, 400), Existe(Out7), Junta(Contenido(V7))]));
  QuitaEnlace(Carp1);
  Check('K4 el servidor sigue vivo', not Fallo(Srv_.Call('delphi_list', ['root', Jaula])));
  Cierra(Srv_);
  // servidor B: sin raiz escribible (S1-S3, F1)
  var Srv2 := Base + '\srv2';
  var Exe2 := CopiaExe(Srv2, RENDERIZADORES);
  var Srv2Leido: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Solo, 'DELPHI_MCP_READONLY_PATHS=' + Solo], 180, '', Exe2, 'ana');
  R := Preview(Srv2Leido, ['path', PruebaSolo, 'component', 'Panel1']);
  JLeido := J(R);
  Check('S1 sin raiz escribible: la captura en nuestra casa, recortada (344x41), nada en la raiz',
    (JLeido['componentRect'].Txt = RECT) and Iguales([JLeido['inlineWidth'].Txt, JLeido['inlineHeight'].Txt],
    [IntToStr(344), IntToStr(41)]) and JLeido['consumed'].Si and (PngsEn(Solo) = nil),
    Dice([Copy(R, 1, 400), Junta(PngsEn(Solo))]));
  // F1 2ai de la 1.18.2 (David, 13-oct): por stdio no hay enlace de descarga, y una captura con inline=false sin out= se
  // quedaba en nuestra casa sin nadie que la recogiera (CAPT-011). Se niega ANTES de dibujar (CAPT-012)
  Antes := Casa(Srv2);
  R := Preview(Srv2Leido, ['path', PruebaSolo, 'component', 'Panel1', 'inline', 'false']);
  var Nuevos := Menos(Casa(Srv2), Antes);
  Check('F1 inline=false sin out= por stdio: se niega ANTES de dibujar (CAPT-012), sin nombrar la casa ni dejar nada',
    Rechazado(R) and Es(R, SR_CAPTURE_SIN_SALIDA) and SinCasa(R) and (Nuevos = nil) and (PngsEn(Solo) = nil),
    Dice([Copy(R, 1, 400), Junta(Nuevos)]));
  // F2 una captura de nuestra casa, plantada a mano (por stdio ya no queda ninguna): delphi_fetch es para los ficheros del
  // agente
  var CasaAna2 := CasaDeCapturas(Srv2, 'ana', '') + '\designer';
  CreaCarpeta(CasaAna2);
  var Uno := CasaAna2 + '\designer-20261013-000000000-f2f2f2f2.png';
  EscribeCrudo(Uno, #$0089'PNG'#13#10#26#10 + StringOfChar('0', 64));
  var F := Srv2Leido.Call('delphi_fetch', ['path', Uno, 'maxbytes', 65536]);
  // la negativa de la JAULA (la casa esta fuera de las raices), no una cualquiera
  Check('F2 delphi_fetch es para los ficheros del agente: la ruta de nuestra casa se niega y no se consume',
    (Es(F, SR_JAIL_FMT) or Es(F, SR_JAIL_LINK_FMT)) and TFile.Exists(Uno), Dice([Copy(F, 1, 300), TFile.Exists(Uno)]));
  Borra(Uno);
  Antes := Casa(Srv2);
  R := Preview(Srv2Leido, ['path', PruebaSolo, 'component', 'Panel1']);
  JLeido := J(R);
  Sueltos := Menos(Casa(Srv2), Antes);
  Check('S2 ...y en linea: viaja recortada (344 de ancho) y se consume', JLeido.Trae('inlineScale') and
    (JLeido['inlineWidth'].Num = 344) and JLeido['consumed'].Si and (Sueltos = nil), Dice([Copy(R, 1, 400), Junta(Sueltos)]));
  // S3
  var Carp2 := CasaDeCapturas(Srv2, 'ana', '') + '\designer';
  var V4 := Fuera + '\v4';
  CreaCarpeta(V4);
  Borra(Carp2);
  CreaCarpeta(ExtractFileDir(Carp2));
  Check('S3a el enlace dentro de nuestra casa de capturas quedo plantado', Junction(Carp2, V4), Carp2);
  R := Preview(Srv2Leido, ['path', PruebaSolo, 'component', 'Panel1']);
  Check('S3 un enlace DENTRO de nuestra casa de capturas: se niega (CAPT-010, sin nombrar la casa) y la victima queda vacia',
    Rechazado(R) and Es(R, SR_CAPTURE_CASA_ENLACE) and SinCasa(R) and (Contenido(V4) = nil),
    Dice([Copy(R, 1, 400), Junta(Contenido(V4))]));
  QuitaEnlace(Carp2);
  Cierra(Srv2Leido);
  // servidor B': la raiz y su entrada de solo lectura en dos formas (S4-S5) las dos formas, pedidas a Windows: SOLO salia
  // corta solo porque el %TEMP% de esta maquina lo es (la carpeta de un usuario de nombre largo), y S4a era un rojo de entorno
  // donde no; sin 8.3 en el volumen no hay dos formas que medir, y se dice (SKIP, que run_all lista) en vez de dar rojo
  // (revisor de baterias de la 1.27)
  var CortaSolo := Corta(Solo);
  var LargaSolo := Larga(Solo);
  if (CortaSolo = '') or SameText(CortaSolo, LargaSolo) then
    Writeln(Format('SKIP S4/S5: la carpeta de solo lectura no tiene forma 8.3 en este volumen (%s)', [LargaSolo]))
  else
  begin
    var Formas: TArray<TArray<string>> := [['S4 la raiz en 8.3 y su entrada en largo', CortaSolo, LargaSolo], ['S5 la raiz en largo y su entrada ' +
      'en 8.3', LargaSolo, CortaSolo]];
    for var Forma in Formas do
    begin
      Srv2Leido := Arranca(['DELPHI_MCP_ROOTS=' + Forma[1], 'DELPHI_MCP_READONLY_PATHS=' + Forma[2]], 180, '', Exe2, 'ana');
      R := Preview(Srv2Leido, ['path', PruebaSolo, 'component', 'Panel1']);
      Check(Forma[0] + ': la captura en nuestra casa, nada dentro de la raiz de solo lectura', J(R)['consumed'].Si and (PngsEn(Solo) = nil),
        Dice([Copy(R, 1, 400), Junta(PngsEn(Solo))]));
      Cierra(Srv2Leido);
    end;
  end;
  // servidor B'': solo lectura y referencias DENTRO del __delphi-temp de una raiz (S6)
  var Raiz3 := Base + '\raiz3';
  CreaCarpeta(Raiz3);
  var Prueba3 := Guarda(Raiz3, 'Prueba.dfm', FORM);
  var Temp3 := Raiz3 + '\' + TEMPORALES;
  var Filas1: TArray<TArray<string>> := [
    ['DELPHI_MCP_READONLY_PATHS', Temp3 + '\ana'],
    ['DELPHI_MCP_READONLY_PATHS', Temp3],
    ['DELPHI_MCP_READONLY_ROOTS', Temp3 + '\ana']];
  for var Fila in Filas1 do
  begin
    var Clave := Fila[0];
    Entrada := Fila[1];
    Srv2Leido := Arranca(['DELPHI_MCP_ROOTS=' + Raiz3, Clave + '=' + Entrada], 180, '', Exe2, 'ana');
    R := Preview(Srv2Leido, ['path', Prueba3, 'component', 'Panel1']);
    Check(Format('S6 %s=%s: la captura en nuestra casa y nada en la raiz',
      [Clave.Substring(11), ExtractRelativePath(Raiz3 + '\', Entrada)]), J(R)['consumed'].Si and (PngsEn(Raiz3) = nil),
      Dice([Copy(R, 1, 400), Junta(PngsEn(Raiz3))]));
  end;
  // servidor D: HTTP con dos workspaces, la ENTREGA a su dueño (E1-E4)
  var Srv4 := Base + '\srv4';
  var Exe4 := CopiaExe(Srv4, RENDERIZADORES);
  var RaizOP := Base + '\op';
  var RaizOtro := Base + '\otro';
  for D in [RaizOP, RaizOtro] do
    CreaCarpeta(D);
  var PruebaOP := Guarda(RaizOP, 'Prueba.dfm', FORM);
  var TOP := 'captura1182-op-0123456789';
  var TOtro := 'captura1182-otro-0123456789';
  Puerto := PuertoLibre;
  EscribeDos(Srv4 + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10'Roots=%s'#10#10'[Workspace.Otro]'#10'Token=%s'#10'Roots=%s'#10, [Puerto, TOP, RaizOP, TOtro, RaizOtro]));
  var Proc4 := ArrancaHttp(Puerto, nil, Exe4, True);
  var Op: TCliente := Cliente(Puerto, TOP, 180, 'ana');
  var Otro: TCliente := Cliente(Puerto, TOtro, 180, 'bob');
  Antes := Casa(Srv4);
  R := Op.Call('delphi_designer', ['command', 'preview', 'path', PruebaOP, 'inline', False], 180);
  JLeido := J(R);
  var Dl := JLeido['download'];
  Nuevos := Menos(Casa(Srv4), Antes);
  var Cap: string;
  if Length(Nuevos) = 1 then
    Cap := Nuevos[0]
  else
    Cap := '';
  Check('E0 el enlace pide la captura por su NOMBRE (?capture=), sin screenshot ni nada de nuestra casa; nada en su raiz',
    (Cap <> '') and (Dl.Txt = '/files?capture=' + ExtractFileName(Cap)) and SinCasa(R) and JLeido['consumedOnDownload'].Si and
    (PngsEn(RaizOP) = nil), Dice([Copy(R, 1, 400), Junta(Nuevos), Junta(PngsEn(RaizOP))]));
  F := Otro.Call('delphi_fetch', ['path', Cap, 'maxbytes', 65536]);
  Check('E1 delphi_fetch de la ruta de la casa: el OTRO workspace no se la lleva, y se queda',
    (Es(F, SR_JAIL_FMT) or Es(F, SR_JAIL_LINK_FMT)) and TFile.Exists(Cap), Dice([Copy(F, 1, 300), TFile.Exists(Cap)]));
  var G := Get(Dl.Txt, TOtro);
  Check('E2 ...ni por el enlace (404: no es de su workspace), y se queda', (G.Codigo = 404) and TFile.Exists(Cap), Dice([G.Codigo, Copy(G.Cuerpo,
    1, 200)]));
  F := Op.Call('delphi_fetch', ['path', Cap, 'maxbytes', 65536]);
  Check('E4 delphi_fetch es para los ficheros del agente: al DUEÑO tambien se le niega, y se queda', (Es(F, SR_JAIL_FMT) or Es(F,
    SR_JAIL_LINK_FMT)) and TFile.Exists(Cap), Dice([Copy(F, 1, 300), TFile.Exists(Cap)]));
  G := Get('/files?path=' + TNetEncoding.URL.Encode(Cap), TOP);
  Check('E5a ?path= de la ruta de la casa: la jaula lo niega (403) y no se consume', (G.Codigo = 403) and TFile.Exists(Cap), Dice([G.Codigo,
    Copy(G.Cuerpo, 1, 200)]));
  for var Malo in ['..\..\settings.ini', 'designer/x.png', 'C:x.png', ''] do
  begin
    G := Get('/files?capture=' + TNetEncoding.URL.Encode(Malo), TOP);
    Check(Format('E5 capture=%s no es un nombre de captura: 400 FILE-044 sin nombrar la casa', [Repr(Malo)]), (G.Codigo = 400) and
      Es(DeUtf8(G.Cuerpo), SR_FILES_CAPTURA_NOMBRE) and SinCasa(DeUtf8(G.Cuerpo)), Dice([G.Codigo, Copy(G.Cuerpo, 1, 200)]));
  end;
  G := Get(Dl.Txt, TOP);
  var G2 := Get(Dl.Txt, TOP);
  Check('E3 su dueño la baja por el enlace (200, el PNG entero), y la segunda vez 404 (consumida)', (G.Codigo = 200) and
    G.Cuerpo.StartsWith(#$0089'PNG'#13#10#26#10) and (G2.Codigo = 404) and not TFile.Exists(Cap), Dice([G.Codigo, G2.Codigo, Copy(G.Cuerpo, 1,
    16)]));
  // E6
  R := Op.Call('delphi_designer', ['command', 'preview', 'path', PruebaOP, 'inline', False], 180);
  var Dl6 := J(R)['download'].Txt;
  var Res6: TArray<TRespuestaHttp>;
  SetLength(Res6, 10);
  var Hilos := EnHilos(10, procedure(I: Integer)
    begin
      Res6[I] := Get(Dl6, TOP);
    end);
  for var H in Hilos do
    H.Start;
  for var H in Hilos do
    H.Espera(60);
  var Bajan := 0;
  var NoEsta := 0;
  var Codigos := '';
  for var X in Res6 do
  begin
    Codigos := Codigos + X.Codigo.ToString + ' ';
    if X.Codigo = 200 then
      Inc(Bajan)
    else if (X.Codigo = 404) and Es(DeUtf8(X.Cuerpo), SR_FILES_CAPTURA_NO_ESTA) and SinCasa(DeUtf8(X.Cuerpo)) then
      Inc(NoEsta);
  end;
  var Restos := Debajo(CasaDeCapturas(Srv4, 'ana', 'Op'));
  Check('E6 diez GET a la vez del mismo enlace: UNA la baja (200), las demas 404 FILE-045 sin nombrar la casa, y no queda nada', (Dl6 <> '') and
    (Bajan = 1) and (NoEsta = 9) and (Restos = nil), Dice([Codigos, Junta(Restos)]));
  Para(Proc4);
  // servidor C: la raiz declarada por un junction (R1)
  var Real_ := Base + '\real';
  CreaCarpeta(Real_);
  var PruebaReal := Guarda(Real_, 'Prueba.dfm', FORM);
  var POREnlace := Base + '\por_enlace';
  Check('R1a la raiz por junction quedo plantada', Junction(POREnlace, Larga(Real_)), POREnlace);
  var Srv3 := Base + '\srv3';
  var Exe3 := CopiaExe(Srv3, RENDERIZADORES);
  var Srv3Leido: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + POREnlace], 180, '', Exe3, 'ana');
  try
    R := Preview(Srv3Leido, ['path', POREnlace + '\Prueba.dfm', 'component', 'Panel1']);
    JLeido := J(R);
    Check('R1 una raiz declarada a traves de un junction: el recorte (344x41) en nuestra casa, nada en la raiz',
      (JLeido['componentRect'].Txt = RECT) and Iguales([JLeido['inlineWidth'].Txt, JLeido['inlineHeight'].Txt],
      [IntToStr(344), IntToStr(41)]) and JLeido['consumed'].Si and (PngsEn(Real_) = nil),
      Dice([Copy(R, 1, 400), Junta(PngsEn(Real_))]));
  finally
    Cierra(Srv3Leido);
    QuitaEnlace(POREnlace);
  end;
  Check('las victimas de fuera, intactas al acabar', (Debajo(Fuera) = nil) and (Menos(Contenido(Fuera), [Fuera + '\v1', Fuera + '\v4',
    Fuera + '\v7']) = nil), Junta(Contenido(Fuera)));
end;

initialization
  Apunta('captura_puertas_1182', 'captura por las puertas 1182', TCapturaPuertas1182);

end.
