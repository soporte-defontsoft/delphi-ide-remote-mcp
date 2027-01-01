unit Bat.EscritorioTamano1293;

{ D17 de la 1.29.3 (caso de campo, 17-nov): el escritorio de un perfil cambio de tamano - de 1920x1080 a 3440x1440,
  alguien entro por escritorio remoto desde un ultrapanoramico - y el agente siguio con las posiciones de antes ("como
  ayer"): su primer toque cayo al lado y tardo veinte minutos en abrir un panel. delphi_desktop no decia nada. Ahora el
  servidor recuerda, por workspace y por perfil y en SU casa (la cache: FicheroDeEscritorioVisto), el tamano del
  escritorio entero de la ultima captura, y si la de ahora es otro lo dice: desktopSizeNote (DESK-030).

  Sin PAServer: el paclient falso (tests/python/paclient_stub.py) corre el lanzador real sobre un "nodo" de mentira que esta
  bateria compila (como test_desktop_ran_1291), que solo dice CAPTURE=/tmp/captura.png; la bateria pone ahi un PNG de
  verdad del tamano que toca.

    Z0 control: la primera captura (1920x1080), sin nada de antes: sin nota
    Z1 control: otra del mismo tamano: sin nota
    Z2 la siguiente es de 3440x1440: desktopSizeNote DESK-030 con los dos tamanos (ROJO contra produccion: nada)
    Z3 control: otra de 3440x1440: sin nota (ya lo sabe)
    Z4 la captura de un GESTO (tap) tambien: de vuelta a 1920x1080, la nota
    Z5 sobrevive a un reinicio: otro servidor con la misma casa, una captura de 3440x1440 dice que era 1920x1080
    Z6 lo recordado vive en la casa del servidor (su cache), nunca en la raiz del agente

  De tests\python\test_escritorio_tamano_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

const
  PROFILE = 'tamano1293';
  NOMBRE = 'NodoTamano';

type
  TEscritorioTamano1293 = class(TPrueba)
  strict private
    Captura_2: string;
    Choques: TArray<string>;
    Dproj: string;
    procedure SinRecuerdosDeChoque;
    function Captura(const Srv: TCliente; const Datos: string; const Args: array of const): TJson;
    function Toque(const Frame: string; const X: string = '10'; const Y: string = '10'): TJson;
  public
    procedure Mide; override;
  end;

procedure TEscritorioTamano1293.SinRecuerdosDeChoque;
begin
  for var P in Choques do
  begin
    if Existe(EscritorioVisto(P)) then
      Borra(EscritorioVisto(P));
  end;
end;

function TEscritorioTamano1293.Captura(const Srv: TCliente; const Datos: string; const Args: array of const): TJson;
begin
  EscribeCrudo(Captura_2, Datos);
  Result := TJson.De(Srv.Call('delphi_desktop', Con(Dic(['command', 'screenshot', 'profile', PROFILE, 'project', Dproj, 'inline',
    False, 'out', Base + '\salida.png']), Args), 240));
end;

function TEscritorioTamano1293.Toque(const Frame: string; const X: string = '10'; const Y: string = '10'): TJson;
begin
  Result := TJson.De(Llama('delphi_desktop', ['command', 'tap', 'profile', PROFILE, 'project', Dproj, 'x', X, 'y', Y, 'frame',
    Frame, 'inline', False, 'out', Base + '\gesto.png'], 240));
end;

procedure TEscritorioTamano1293.Mide;
begin
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // un perfil SOLO de esta bateria: lo recordado va por workspace y perfil, y la cache de las baterias es comun
  var Prjdir := Base + '\proj';
  Dproj := Prjdir + '\' + NOMBRE + '.dproj';
  var Deploy := Scratch + '\' + NOMBRE;
  // donde el servidor la pide (medido con el registro del paclient falso: --get=NodoTamano/captura.png): la carpeta desplegada
  // del proyecto del nodo, con el nombre de la que dijo CAPTURE=
  Captura_2 := Deploy + '\captura.png';
  // lo recordado: <cache>\desktops\<carpeta del workspace>\<perfil>.txt; por stdio no hay token y el workspace es '_local'
  var Recuerdo := EscritorioVisto(PROFILE);
  if Existe(Recuerdo) then
  begin
    // de una vuelta anterior: Z0 mide "sin nada de antes"
    Borra(Recuerdo);
  end;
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
  // revisor del paisaje de la 1.29.3: dos perfiles cuyo Slug es el mismo ('_' pasa a '-'): compartian lo recordado
  Choques := ['choque_1293', 'choque-1293'];
  for var P in Choques do
    AppdataPerfil(Base, P, '127.0.0.1');
  SinRecuerdosDeChoque;
  Env := Env + ['APPDATA=' + Ad];
  Env := Env + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  var PNG1920 := UnPng(1920, 1080);
  var PNG3440 := UnPng(3440, 1440);
  Arranca(Env, 300, '', '', 'escritorio-tamano');
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
  Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
  Escribe(Prjdir + '\' + NOMBRE + '.dpr', Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'begin'#10'  ' +
      'Writeln(''CAPTURE=/tmp/captura.png'');'#10'end.'#10, [NOMBRE])));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
  var Salida := B['output'];
  Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
    Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
  CreaCarpeta(Deploy);
  CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
  var J := Captura(Srv, PNG1920, []);
  Check('Z0 control: la primera captura (1920x1080), sin nada de antes: sin nota', not J.Trae('desktopSizeNote') and
    J['frame'].Trae('@1920x1080+0+0'), J.Txt);
  J := Captura(Srv, PNG1920, []);
  // 'frame' in j: una captura que fallo tampoco trae nota (revisor del paisaje del diff de la 1.29.3, 21-nov)
  Check('Z1 control: otra del mismo tamano, sin nota', J.Trae('frame') and not J.Trae('desktopSizeNote'), J.Txt);
  J := Captura(Srv, PNG3440, []);
  var Nota := J['desktopSizeNote'];
  Check('Z2 la siguiente es de 3440x1440: DESK-030 con los dos tamanos (ROJO: nada)',
    Abre(Nota.Txt, SN_DESKTOP_CAMBIO_DE_TAMANO_FMT) and Nota.Trae('1920x1080') and Nota.Trae('3440x1440'), J.Txt);
  J := Captura(Srv, PNG3440, []);
  Check('Z3 control: otra de 3440x1440, sin nota (ya lo sabe)', J.Trae('frame') and not J.Trae('desktopSizeNote'), J.Txt);
  EscribeCrudo(Captura_2, PNG1920);
  J := TJson.De(Llama('delphi_desktop', ['command', 'tap', 'profile', PROFILE, 'project', Dproj, 'x', '10', 'y', '10',
    'inline', False, 'out', Base + '\gesto.png'], 240));
  Nota := J['desktopSizeNote'];
  Check('Z4 la captura de un gesto tambien: de vuelta a 1920x1080, la nota',
    Abre(Nota.Txt, SN_DESKTOP_CAMBIO_DE_TAMANO_FMT) and Nota.Trae('3440x1440') and Nota.Trae('1920x1080'), J.Txt);
  Arranca(Env, 300, '', '', 'escritorio-tamano-2');
  J := Captura(Srv, PNG3440, []);
  Nota := J['desktopSizeNote'];
  Check('Z5 sobrevive a un reinicio: otro servidor, una de 3440x1440 dice que era 1920x1080',
    Abre(Nota.Txt, SN_DESKTOP_CAMBIO_DE_TAMANO_FMT) and Nota.Trae('1920x1080'), J.Txt);
  var Dentro_ := LosQue(Debajo(Base), function(const Ruta: string): Boolean
begin
  Result := (ExtractFileName(Ruta) = ExtractFileName(Recuerdo));
end);
  Check('Z6 lo recordado vive en la casa del servidor (su cache), nunca en la raiz del agente', TFile.Exists(Recuerdo) and
    (TextoUtf8(Recuerdo).Trim = '3440x1440') and (Dentro_ = nil), Dice([Recuerdo, Junta(Dentro_)]));
  // el paso 1 de D17, sin tocar el nodo: (a) el frame lleva el escritorio entero de la captura detras, '/WxH' (FrameOf; el de
  // una con region= no es su srcWxsrcH); (b) ANTES de pulsar, un frame de otro escritorio que el recordado se niega, solo
  // cuando se sabe; (c) DESPUES, la captura del gesto de otro tamano que su frame, se dice
  Check('F1 (a) la captura entera lleva el escritorio en el frame: .../3440x1440',
    J['frame'].Txt.EndsWith('@3440x1440+0+0/3440x1440'), J['frame'].Txt);
  J := Captura(Srv, PNG3440, ['region', '10,20,200,100']);
  Check('F1b ...y la de una region tambien, detras de su recorte: 200x100@200x100+10+20/3440x1440',
    J['frame'].Txt = '200x100@200x100+10+20/3440x1440', J['frame'].Txt);
  J := Toque('1280x536@3440x1440+0+0');
  Check('F2 (a) un frame de antes, sin escritorio detras: pulsa como siempre, sin negativa ni nota', J['ran'].Si and
    not J.Trae('gestureFrameNote') and not J.Trae('error'), J.Txt);
  R := Llama('delphi_desktop', ['command', 'tap', 'profile', PROFILE, 'project', Dproj, 'x', '10', 'y', '10', 'frame',
    '1280x720@1920x1080+0+0/1920x1080'], 240);
  Check('F3 (b) recordado 3440x1440 y un frame de 1920x1080: DESK-031 y NO pulsa (ROJO: CAPT-004 en produccion)',
    Abre(R, SR_DESKTOP_FRAME_OTRO_ESCRITORIO_FMT) and R.Contains('1920x1080') and R.Contains('3440x1440') and
    not R.Contains('"ran"'), Copy(R, 1, 400));
  J := Toque('1280x536@3440x1440+0+0/3440x1440');
  Check('F4 (b) control: el frame del escritorio recordado pulsa, sin nota', J['ran'].Si and not J.Trae('gestureFrameNote'),
    J.Txt);
  // el escritorio cambia sin una captura en medio
  EscribeCrudo(Captura_2, PNG1920);
  J := Toque('1280x536@3440x1440+0+0/3440x1440');
  Nota := J['gestureFrameNote'];
  Check('F5 (c) cambio sin captura en medio: pulsa, y su captura (1920x1080) contra su frame (3440x1440) se dice',
    J['ran'].Si and Abre(Nota.Txt, SN_DESKTOP_GESTO_OTRO_ESCRITORIO_FMT) and Nota.Trae('1920x1080') and
    Nota.Trae('3440x1440') and J.Trae('desktopSizeNote'), J.Txt);
  if Existe(Recuerdo) then
    Borra(Recuerdo);
  J := Toque('1280x536@3440x1440+0+0/3440x1440');
  Check('F6 (b) sin nada recordado no se adivina: pulsa', J['ran'].Si and not J.Trae('error'), J.Txt);
  // revisor del paisaje de la 1.29.3. Lo recordado es ahora 1920x1080 (la captura de F6). Regla 7: DESK-031 lo recorrian solo
  // los tap; los demas gestos con x,y pasan por el mismo sitio
  var Otro := '1280x536@3440x1440+0+0/3440x1440';
  var LosG1: TArray<string> := ['double-tap', 'drag', 'scroll', 'hover', 'type'];
  var LosExtra1: TArray<TJson> := [Dic([]), Dic(['tox', '20', 'toy', '20']), Dic(['clicks', 2]), Dic([]), Dic(['text', 'a'])];
  for var N1 := 0 to 4 do
  begin
    var G := LosG1[N1];
    var Extra := LosExtra1[N1];
    R := Llama('delphi_desktop', Con(Dic(['command', G, 'profile', PROFILE, 'project', Dproj, 'x', '10', 'y', '10', 'frame', Otro]),
      Extra), 240);
    Check(Format('F7 %s con el frame de otro escritorio: DESK-031 y no se hace', [G]),
      Abre(R, SR_DESKTOP_FRAME_OTRO_ESCRITORIO_FMT) and not R.Contains('"ran"'), Copy(R, 1, 300));
  end;
  J := TJson.De(Llama('delphi_desktop', ['command', 'type', 'profile', PROFILE, 'project', Dproj, 'text', 'a', 'frame', Otro,
    'inline', False, 'out', Base + '\gesto.png'], 240));
  Check('F8 type SIN x,y con un frame: no apunta a nada, ni DESK-031 ni DESK-032 (ROJO sin el arreglo: DESK-032)',
    J['ran'].Si and not J.Trae('error') and not J.Trae('gestureFrameNote'), J.Txt);
  // R3: dos perfiles con el mismo Slug, cada uno con lo suyo
  EscribeCrudo(Captura_2, PNG1920);
  J := TJson.De(Llama('delphi_desktop', ['command', 'screenshot', 'profile', Choques[0], 'project', Dproj, 'inline', False,
    'out', Base + '\salida.png'], 240));
  // sin esta captura no hay nada que heredar y F9 pasaria aunque se quitara NombreSinChoques (revisor del paisaje)
  Check('F9 fixture: la captura de choque_1293 se hizo (deja su tamano recordado)', J.Trae('frame'), J.Txt);
  EscribeCrudo(Captura_2, PNG3440);
  J := TJson.De(Llama('delphi_desktop', ['command', 'screenshot', 'profile', Choques[1], 'project', Dproj, 'inline', False,
    'out', Base + '\salida.png'], 240));
  Check('F9 la primera captura de choque-1293 no hereda lo de choque_1293 (mismo Slug): sin DESK-030 (ROJO sin el arreglo)',
    J.Trae('frame') and not J.Trae('desktopSizeNote'), J.Txt);
  // R6: la casa se lee DESPUES de la puerta: un servidor que no deja ese escritorio (DesktopHosts sin su host) dice su
  // negativa, no DESK-031 (que miraba lo recordado antes de preguntar). Lo recordado de PROFILE: 1920x1080
  Srv := Arranca(Env + ['DELPHI_MCP_DESKTOP_HOSTS=192.0.2.1'], 300, '', '', 'escritorio-tamano-3');
  R := Llama('delphi_desktop', ['command', 'tap', 'profile', PROFILE, 'project', Dproj, 'x', '10', 'y', '10', 'frame',
    '1280x536@3440x1440+0+0/3440x1440'], 240);
  Check('F10 un escritorio que el operador no deja: su negativa, no DESK-031 (ROJO sin el arreglo: DESK-031)',
    Abre(R, SR_DESKTOP_HOST_DENIED_FMT) and not R.Contains('"ran"'), Copy(R, 1, 300));
  SinRecuerdosDeChoque;
  if Existe(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('escritorio_tamano_1293', 'delphi_desktop dice que el escritorio cambio de tamano 1.29.3 (D17)',
    TEscritorioTamano1293);

end.
