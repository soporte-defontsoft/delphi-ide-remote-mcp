unit Bat.RegionFrame133;

{ E2E battery for 1.33 - region measured on the image of a frame (David, 9-dic-2026).

  With frame, EVERY coordinate of a call is a pixel of the image that frame came with: x,y since 1.29, and
  region since 1.33. Cropping what the agent saw on a shrunk image meant dividing by the scale by hand, the
  very thing CAPT-003 forbids. One converter for both tools: Lsp.InlineImages.FrameRegion, next to FramePoint.
  delphi_desktop goes through a fake node and a fake paclient (nothing moves on a real desktop), delphi_adb
  through a fake adb whose screen is twice its screencap (tapScale 2), so the adb side also proves that the
  scale measured BEFORE the crop takes the region from screen pixels to PNG pixels.

    F0 the contract: frame names region (SP_CAPTURE_FRAME), and region of desktop says so (A0: adb's)
    F1 desktop screenshot, region + frame of a half-size image: the desktop crop is twice it
    F2 desktop tap, x,y and region on the same frame: the node gets the desktop point, the crop the region
    F3 desktop region that does not fit the image of its frame: CAPT-018, and the node does NOT run
    F4 control desktop: region without frame, in desktop pixels, as before
    A1 adb screenshot, region + frame of a full capture with tapScale 2: the PNG crop is region / 2 of the screen
    A2 adb tap measured on that crop with its frame: input tap on the screen
    A3 adb region that does not fit its frame: CAPT-018, and adb is not even launched
    A4 control adb: region without frame with tapScale 2 - the answer is the same as before the reorder
    F5 desktop region of ten digits on a frame: CAPT-018 (X + W overflowed an Integer and the check let it through;
       D7 of the 1.33 reviewers), and the node does NOT run
    F6 desktop screenshot with frame and no region: CAPT-019, nothing runs (it was silently ignored, even a
       malformed one; D8). key takes a frame alone since 1.40 (the answer shows that part again), and a malformed one
       is refused as what it is, CAPT-004
    A5 adb screenshot with frame and no region: CAPT-019, adb not even launched (D8)
    F7 desktop screenshot, region + a frame of ANOTHER desktop and no remembered size (the check before cannot
       know): the capture says DESK-039 - the note after it only looked at gestures (D13 of the 1.33 reviewers)

  De tests\python\test_region_frame_133.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

const
  PROFILE = 'regionframe133';
  NOMBRE = 'NodoRegionFrame';
  FRAME_MITAD = '640x360@1280x720+0+0';

type
  TRegionFrame133 = class(TPrueba)
  strict private
    Dproj: string;
    Lineas_: string;
    Sa: TCliente;
    Tools: TJson;
    function Gesto(const Srv_: TCliente; const Cmd: string; Extra: TJson): string;
    function ArgsDelNodo(const R: string): string;
    function Adb(const Kw: array of const): string;
    function Ordenes: TArray<TArray<string>>;
    function Prop(const Tool: string; const P: string): TJson;
  public
    procedure Mide; override;
  end;

function TRegionFrame133.Gesto(const Srv_: TCliente; const Cmd: string; Extra: TJson): string;
begin
  Result := Srv_.Call('delphi_desktop', Con(Dic(['command', Cmd, 'profile', PROFILE, 'project', Dproj, 'inline', False, 'out',
    Base + '\g.png']), Extra), 240);
end;

{ Lo que el nodo de mentira recibio, de su linea ARGS: en la respuesta ('' si el nodo no corrio). }
function TRegionFrame133.ArgsDelNodo(const R: string): string;
begin
  for var Linea in Lineas(R.Replace('\n', #10).Replace('\r', #10)) do
  begin
    if Linea.Contains('ARGS:') then
      Exit(((EnDos(Linea, 'ARGS:')[1]).Split(['"'])[0]).Trim);
  end;
  Result := '';
end;

function TRegionFrame133.Adb(const Kw: array of const): string;
begin
  Result := Sa.Call('delphi_adb', Une(['device', 'FALSO1'], Kw), 60);
end;

function TRegionFrame133.Ordenes: TArray<TArray<string>>;
begin
  Result := OrdenesDeAdb(Lineas_);
end;

function TRegionFrame133.Prop(const Tool: string; const P: string): TJson;
begin
  Result := Tools[Tool]['inputSchema']['properties'][P]['description'];
end;

procedure TRegionFrame133.Mide;
begin
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
  var Prjdir := Base + '\proj';
  Dproj := Prjdir + '\' + NOMBRE + '.dproj';
  var Deploy := Scratch + '\' + NOMBRE;
  var Captura := Deploy + '\captura.png';
  var Recuerdo := EscritorioVisto(PROFILE);
  if Existe(Recuerdo) then
    Borra(Recuerdo);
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
  // la imagen que el agente miro: la captura de 1280x720 servida a la mitad
  var Srv_: TCliente := Arranca(Env, 300, '', '', 'region-frame');
  Tools := PorClave(TJson.De(Srv_.Entera('tools/list', Obj([]))).Debe('result').Debe('tools').Lista, 'name');
  // (delphi_adb solo se anuncia donde se declaran dispositivos: su contrato, en A0 con su servidor)
  Check('F0 el contrato: el frame de delphi_desktop nombra region, y su region lo dice',
    Prop('delphi_desktop', 'frame').Trae('x,y and region are then pixels of THAT image') and
    Prop('delphi_desktop', 'region').Trae('(with frame, of that image)'),
    Dice([Copy(Prop('delphi_desktop', 'frame').Txt, 1, 120), Copy(Prop('delphi_desktop', 'region').Txt, 1, 120)]));
  var R := Srv_.Call('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
  Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
  Escribe(Prjdir + '\' + NOMBRE + '.dpr', Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'var'#10'  I: ' +
      'Integer;'#10'  S: string;'#10#10'begin'#10'  S := '''';'#10'  for I := 2 to ParamCount do'#10'    S := S + '' '' ' +
      '+ ParamStr(I);'#10'  Writeln(''[NODE-990] ARGS:'' + S);'#10'  Writeln(''CAPTURE=/tmp/captura.png'');'#10'  ' +
      'Writeln(''  1 visible windows:'');'#10'  Writeln(''  WINDOW 0 0 1280 720 Grande'');'#10'end.'#10, [NOMBRE])));
  var B := TJson.De(Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
  var Salida := B['output'];
  Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
    Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
  CreaCarpeta(Deploy);
  CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
  EscribeCrudo(Captura, UnPng(1280, 720));
  // F1: la region 50,25,150,100 de la imagen a la mitad es 100,50,300,200 del escritorio
  var J := TJson.De(Gesto(Srv_, 'screenshot', Dic(['region', '50,25,150,100', 'frame', FRAME_MITAD])));
  Check('F1 screenshot con region+frame: el recorte del escritorio es el doble (100,50,300,200), con su origin y su frame',
    (J['region'].Txt = '100,50,300,200') and MismoJson(J['origin'], Dic(['x', 100, 'y', 50])) and
    J['frame'].Txt.StartsWith('300x200@300x200+100+50'), Dice([J['region'].Txt, J['origin'].Txt, J['frame'].Txt]));
  // F2: x,y y region del MISMO frame: el punto (100,50) de la imagen es (200,100) del escritorio
  R := Gesto(Srv_, 'tap', Dic(['x', '100', 'y', '50', 'region', '50,25,150,100', 'frame', FRAME_MITAD]));
  J := TJson.De(R);
  Check('F2 tap con x,y y region del mismo frame: el nodo recibe "200 100", el recorte es 100,50,300,200, sin gestureNote',
    (ArgsDelNodo(R) = '200 100') and (J['region'].Txt = '100,50,300,200') and not J.Trae('gestureNote'),
    Dice([ArgsDelNodo(R), J['region'].Txt, J['gestureNote'].Txt]));
  // F3: 600+100 se sale de los 640 de la imagen del frame
  R := Gesto(Srv_, 'screenshot', Dic(['region', '600,300,100,100', 'frame', FRAME_MITAD]));
  Check('F3 una region que no cabe en la imagen de su frame: CAPT-018, y el nodo NO corre',
    Abre(R, SR_CAPTURE_FRAME_REGION_OUT_FMT) and R.Contains('640x360') and (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  // F5: una region de diez cifras: X + W desbordaba y pasaba la comprobacion (D7)
  R := Gesto(Srv_, 'screenshot', Dic(['region', '2147483000,0,2000,1', 'frame', FRAME_MITAD]));
  Check('F5 una region de diez cifras: CAPT-018 y el nodo NO corre (ROJO contra el build sin D7)',
    Abre(R, SR_CAPTURE_FRAME_REGION_OUT_FMT) and (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  // F6: frame sin region en screenshot y en key (no llevan x,y): se ignoraba sin decirlo (D8)
  var LosOrden1: TArray<string> := ['screenshot', 'key'];
  var LosExtra1: TArray<TJson> := [Dic([]), Dic(['code', 'enter'])];
  var LosQue1: TArray<string> := [SR_CAPTURE_FRAME_SIN_REGION, SR_CAPTURE_FRAME_BAD_FMT];
  for var N1 := 0 to 1 do
  begin
    var Orden := LosOrden1[N1];
    var Extra := LosExtra1[N1];
    var Que := LosQue1[N1];
    R := Gesto(Srv_, Orden, TJson.De(EnJson(Con(Dic(['frame', 'esto no es un frame']), Extra))));
    Check(Format('F6 %s con un frame malo y sin region: se niega y el nodo NO corre (ROJO contra el build sin D8)', [Orden]),
      Abre(R, Que) and (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  end;
  // F7: sin tamano recordado (la comprobacion de antes no puede saberlo), un frame de otro escritorio
  if Existe(Recuerdo) then
    Borra(Recuerdo);
  J := TJson.De(Gesto(Srv_, 'screenshot', Dic(['region', '50,25,150,100', 'frame', FRAME_MITAD + '/2560x1440'])));
  Check('F7 region con el frame de otro escritorio y nada recordado: la captura lo dice (DESK-039; ROJO contra el build ' +
      'sin D13)', Es(J['gestureFrameNote'].Txt, SN_DESKTOP_REGION_OTRO_ESCRITORIO_FMT), Copy(J.Txt, 1, 400));
  // F4: lo que ya funcionaba, sin frame, en pixeles del escritorio
  J := TJson.De(Gesto(Srv_, 'screenshot', Dic(['region', '100,50,300,200'])));
  Check('F4 control: region sin frame, en pixeles del escritorio, como siempre', (J['region'].Txt = '100,50,300,200') and
    J['frame'].Txt.StartsWith('300x200@300x200+100+50'), Dice([J['region'].Txt, J['frame'].Txt]));
  // delphi_adb, con tapScale 2
  var RaizADB := Base + '\adb';
  CreaCarpeta(RaizADB);
  var Sc: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + RaizADB], 300, '', '', 'region-frame-stubs');
  var ADBIN := DeMentira(Sc, RaizADB + '\stubs', 'AdbEscala', '''
      var Aqui := ExtractFilePath(ParamStr(0));
      var A: TArray<string> := [];
      for var I := 1 to ParamCount do
        A := A + [ParamStr(I)];
      if (Length(A) >= 1) and (A[0] = 'start-server') then
        Exit;
      TFile.AppendAllText(TPath.Combine(Aqui, 'lineas.txt'), string(GetCommandLine) + #13#10, TEncoding.UTF8);
      if (Length(A) >= 2) and (A[0] = '-s') then
        A := Copy(A, 2, MaxInt);
      if (Length(A) >= 1) and (A[0] = 'get-state') then
        Writeln('device')
      else if (Length(A) >= 2) and (A[0] = 'exec-out') and A[1].StartsWith('screencap -p') then
      begin
        var B := TFile.ReadAllBytes(TPath.Combine(ExtractFilePath(ParamStr(0)), 'base.png'));
        Write('Physical size: 80x40'#10'Physical density: 160'#10);
        Flush(Output);
        FileWrite(GetStdHandle(STD_OUTPUT_HANDLE), B[0], Length(B));
      end;

    ''');
  // el adb que nombra el SDK va FUERA de la jaula: uno en una carpeta que la sesion escribe no se lanza (ADB-035)
  var ADB_2 := OtraCarpeta('region-frame-133' + '-fuera') + '\AdbEscala.exe';
  CopiaFichero(ADBIN, ADB_2);
  Lineas_ := ExtractFileDir(ADB_2) + '\lineas.txt';
  // el PNG: la MITAD de la pantalla
  EscribeCrudo(ExtractFileDir(ADB_2) + '\base.png', UnPng(40, 20));
  var Appd := AppdataPerfil(Base + '\adb-ad', 'mcp-region-frame-133', '127.0.0.1');
  ApuntaAdb(Appd, ADB_2);
  Sa := Arranca(['DELPHI_MCP_ROOTS=' + RaizADB, 'APPDATA=' + Appd, 'DELPHI_MCP_ADB_DEVICES=FALSO1'], 120, '', '',
    'region-frame-adb');
  var AdbTool := Primero(TJson.De(Sa.Entera('tools/list', Obj([]))).Debe('result').Debe('tools').Lista,
    function(const XLeido: TJson): Boolean
begin
  Result := (XLeido.Debe('name').Txt = 'delphi_adb');
end);
  var AdbProps := AdbTool['inputSchema']['properties'];
  Check('A0 el contrato: el frame de delphi_adb nombra region, y su region lo dice',
    AdbProps['frame']['description'].Trae('x,y and region are then pixels of THAT image') and
    AdbProps['region']['description'].Trae('(with frame, of that image)'),
    Dice([Copy(AdbProps['frame']['description'].Txt, 1, 120), Copy(AdbProps['region']['description'].Txt, 1, 120)]));
  // la captura entera: PNG 40x20 de una pantalla 80x40 -> su frame dice 40x20@80x40
  var Entera := TJson.De(Adb(['command', 'screenshot']));
  Check('preparacion: la captura entera trae tapScale 2 y el frame de la pantalla',
    (Entera['frame'].Txt = '40x20@80x40+0+0') and MismoJson(Entera['tapScale'], Dic(['x', 2, 'y', 2])),
    Dice([Entera['frame'].Txt, Entera['tapScale'].Txt]));
  var O := Ordenes;
  Check('A0b la captura es UNA orden de adb, y la del dispositivo le llega entera (ROJO en la 1.39.0: cinco)',
    (Length(O) = 1) and Iguales(Copy(O[0], 0, 3), ['-s', 'FALSO1', 'exec-out']) and (Length(O[0]) = 4), Dichas(O));
  // A1: 10,5,20,10 de esa imagen = 20,10,40,20 de la pantalla = 10,5,20,10 del PNG
  J := TJson.De(Adb(['command', 'screenshot', 'region', '10,5,20,10', 'frame', Entera['frame'].Copia]));
  Check('A1 screenshot con region+frame y tapScale 2: el recorte del PNG 10,5,20,10, con origin, y su frame en la pantalla',
    (J['region'].Txt = '10,5,20,10') and MismoJson(J['origin'], Dic(['x', 10, 'y', 5])) and (J['croppedFrom'].Txt = '40x20') and
    (J['frame'].Txt = '20x10@40x20+20+10') and MismoJson(J['tapScale'], Dic(['x', 2, 'y', 2])), Copy(J.Txt, 1, 400));
  Ordenes;
  // A2: (0,0) del recorte es (20,10) de la pantalla
  var T := Adb(['command', 'tap', 'x', 0, 'y', 0, 'frame', J['frame'].Copia]);
  O := Ordenes;
  Check('A2 un tap medido sobre ese recorte con su frame cae en la pantalla (20,10)',
    (Length(O) = 1) and Iguales(O[0], ['-s', 'FALSO1', 'shell', 'input', 'tap', '20', '10']), Dice([Copy(T, 1, 200), Dichas(O)]));
  // A3: 30+20 se sale de los 40 de la imagen
  T := Adb(['command', 'screenshot', 'region', '30,15,20,10', 'frame', Entera['frame'].Copia]);
  Check('A3 una region que no cabe en su frame: CAPT-018, y adb ni se lanza', Abre(T, SR_CAPTURE_FRAME_REGION_OUT_FMT) and
    (Ordenes = nil), Copy(T, 1, 300));
  // A5: frame sin region en screenshot (D8)
  T := Adb(['command', 'screenshot', 'frame', Entera['frame'].Copia]);
  Check('A5 screenshot con frame y sin region: CAPT-019 y adb ni se lanza (ROJO contra el build sin D8)',
    Abre(T, SR_CAPTURE_FRAME_SIN_REGION) and (Ordenes = nil), Copy(T, 1, 300));
  // A4: lo que ya funcionaba, sin frame: la region en pixeles del PNG, y el frame en los de la pantalla
  J := TJson.De(Adb(['command', 'screenshot', 'region', '10,5,20,10']));
  Check('A4 control: region sin frame con tapScale 2, la misma respuesta que antes del reorden',
    (J['region'].Txt = '10,5,20,10') and MismoJson(J['origin'], Dic(['x', 10, 'y', 5])) and (J['image'].Txt = '40x20') and
    (J['frame'].Txt = '20x10@40x20+20+10') and Es(J['note'].Txt, SN_ADB_TAP_SCALE_FMT), Copy(J.Txt, 1, 400));
  if Existe(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('region_frame_133', 'region measured on the image of a frame, delphi_desktop and delphi_adb 1.33', TRegionFrame133);

end.
