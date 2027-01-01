unit Bat.RegionGesto1294;

{ 1.29.4, la revision de mensajes del 23-nov (lo que le mandabamos a Hermes): los tres pasos de delphi_desktop.

    1. region= tambien en los gestos: el 23,8 % de los gestos con imagen iban seguidos de un screenshot, casi
       siempre con region, para leer un detalle. Ahora el gesto recorta la captura que VUELVE (el gesto va donde
       dicen x,y); en hover, la region del agente manda sobre el recuadro del puntero. window= sigue siendo solo de
       screenshot, y overview/status no llevan region (DESK-004).
    2. CAPT-001 ya no repite como pulsar (lo dice CAPT-003, que va con toda imagen en linea, y ahora con "never
       divide"); CAPT-016 y CAPT-017, cortas.
    3. windowsNote (DESK-006/007) solo con screenshot y overview, no con cada gesto; "windows" sigue en todos.

  Sin PAServer: el paclient falso corre el lanzador real sobre un "nodo" de mentira que repite sus argumentos, dice
  CAPTURE= y lista dos ventanas (el mismo banco que test_hover_1293).

    R0 el contrato: region anuncia los gestos (ROJO contra la 1.29.3: "screenshot OPTIONAL")
    R1 tap con region: el nodo recibe "600 300" (el gesto, entero); region, origin y frame del recorte; DESK-009
    R2 drag con region: los dos puntos al nodo tal cual; el recorte de la region
    R3 hover con region: manda la del agente (no el recuadro del puntero); el puntero en (100,50) del recorte
    R4 hover con region que no lo contiene: DESK-035 con sus pixeles del escritorio
    R5 window con tap, y region con overview: DESK-004, y el nodo NO corre
    R6 windowsNote: un tap trae "windows" sin su nota; screenshot la trae
    R7 en linea sin out=: CAPT-001 corta + CAPT-016, sin "measure x,y"; frameNote (CAPT-003) con "never divide"
    R8 en linea con out=: CAPT-017, sin CAPT-016
    R9 control: un tap sin region trae la captura entera
    R10 un gesto que pulsa FUERA de su region: DESK-036 con sus pixeles del escritorio (el tap de R1, y el drag
        que se suelta fuera); dentro, ninguna (R2, R11); el hover fuera (R4) se queda con la suya, sin otra
        (ROJO contra la candidata del 23-nov 18:29: el double-tap de Hermes de las 18:51 pulso fuera sin aviso)

  De tests\python\test_region_gesto_1294.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

const
  PROFILE = 'region1294';
  NOMBRE = 'NodoRegion';

type
  TRegionGesto1294 = class(TPrueba)
  strict private
    Dproj: string;
    function Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const): string;
    function ArgsDelNodo(const R: string): string;
  public
    procedure Mide; override;
  end;

function TRegionGesto1294.Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const): string;
begin
  var A := Obj(['command', Cmd, 'profile', PROFILE, 'project', Dproj, 'inline', False, 'out', Base + '\g.png']);
  Anade(A, Extra);
  Result := Srv.Call('delphi_desktop', A, 240);
end;

{ Lo que el nodo de mentira recibio, de su linea ARGS: en la respuesta ('' si el nodo no corrio). }
function TRegionGesto1294.ArgsDelNodo(const R: string): string;
begin
  for var Linea in Lineas(R.Replace('\n', #10).Replace('\r', #10)) do
  begin
    if Linea.Contains('ARGS:') then
      Exit(((EnDos(Linea, 'ARGS:')[1]).Split(['"'])[0]).Trim);
  end;
  Result := '';
end;

procedure TRegionGesto1294.Mide;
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
  Arranca(Env, 300);
  var Tools := TJson.De(Srv.Entera('tools/list', Obj([]))).Debe('result').Debe('tools');
  var D := Primero(Tools.Lista, function(const XLeido: TJson): Boolean
begin
  Result := (XLeido.Debe('name').Txt = 'delphi_desktop');
end);
  var RegionDesc := D['inputSchema']['properties']['region']['description'];
  Check('R0 el contrato: region anuncia los gestos (ROJO: "screenshot OPTIONAL")',
    RegionDesc.Txt.StartsWith('screenshot and every gesture OPTIONAL') and RegionDesc.Trae('Not with window'),
    Copy(RegionDesc.Txt, 1, 200));
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
  Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
  Escribe(Prjdir + '\' + NOMBRE + '.dpr', Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'var'#10'  I: ' +
      'Integer;'#10'  S: string;'#10#10'begin'#10'  S := '''';'#10'  for I := 2 to ParamCount do'#10'    S := S + '' '' ' +
      '+ ParamStr(I);'#10'  Writeln(''[NODE-990] ARGS:'' + S);'#10'  Writeln(''CAPTURE=/tmp/captura.png'');'#10'  ' +
      'Writeln(''  2 visible windows:'');'#10'  Writeln(''  WINDOW 0 0 1280 720 Grande'');'#10'  Writeln(''  WINDOW ' +
      '1000 330 165 59 Tip'');'#10'end.'#10, [NOMBRE])));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
  var Salida := B['output'];
  Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
    Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
  CreaCarpeta(Deploy);
  CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
  EscribeCrudo(Captura, UnPng(1280, 720));
  R := Gesto(Srv, 'tap', ['x', '600', 'y', '300', 'region', '100,50,300,200']);
  var J := TJson.De(R);
  Check('R1 tap con region: el gesto entero al nodo ("600 300"), y vuelve el recorte con su origin, su frame y DESK-009',
    (ArgsDelNodo(R) = '600 300') and (J['region'].Txt = '100,50,300,200') and MismoJson(J['origin'], Dic(['x', 100, 'y', 50])) and
    J['frame'].Txt.StartsWith('300x200@300x200+100+50') and Es(J['note'].Txt, SN_ADBLINUX_CROP_NOTE_FMT) and
    (Length(J['windows'].Lista) = 2), Dice([ArgsDelNodo(R), J['region'].Txt, J['origin'].Txt, J['frame'].Txt,
    Copy(J['note'].Txt, 1, 60)]));
  var Nota := J['gestureNote'];
  Check('R10a el tap de R1 pulso (600,300), fuera de 100,50,300,200: DESK-036 con esos pixeles del escritorio',
    Es(Nota.Txt, SN_DESKTOP_GESTO_FUERA_FMT) and Nota.Txt.StartsWith('[DESK-036] tap acted at (600,300)'), Nota.Txt);
  R := Gesto(Srv, 'drag', ['x', '10', 'y', '20', 'tox', '400', 'toy', '300', 'region', '0,0,640,360']);
  J := TJson.De(R);
  Check('R2 drag con region: los dos puntos al nodo tal cual, y el recorte de la region',
    ArgsDelNodo(R).EndsWith('10 20 400 300') and (J['region'].Txt = '0,0,640,360') and
    J['frame'].Txt.StartsWith('640x360@640x360+0+0') and not J.Trae('gestureNote'),
    Dice([ArgsDelNodo(R), J['region'].Txt, J['frame'].Txt, J['gestureNote'].Txt]));
  R := Gesto(Srv, 'drag', ['x', '10', 'y', '20', 'tox', '700', 'toy', '500', 'region', '0,0,640,360']);
  J := TJson.De(R);
  Nota := J['gestureNote'];
  Check('R10b drag que empieza dentro y se suelta fuera (700,500): DESK-036 con donde se suelta',
    ArgsDelNodo(R).EndsWith('10 20 700 500') and Es(Nota.Txt, SN_DESKTOP_GESTO_FUERA_FMT) and
    Nota.Txt.StartsWith('[DESK-036] drag acted at (700,500)'), Dice([ArgsDelNodo(R), Nota.Txt]));
  J := TJson.De(Gesto(Srv, 'double-tap', ['x', '150', 'y', '100', 'region', '100,50,300,200']));
  Check('R11 double-tap dentro de su region: sin gestureNote', (J['region'].Txt = '100,50,300,200') and
    not J.Trae('gestureNote'), Dice([J['region'].Txt, J['gestureNote'].Txt]));
  R := Gesto(Srv, 'hover', ['x', '100', 'y', '50', 'region', '0,0,400,300']);
  J := TJson.De(R);
  Nota := J['hoverNote'];
  Check('R3 hover con region: manda la del agente (no el recuadro 0,0,580,210 del puntero); puntero en (100,50)',
    (ArgsDelNodo(R) = 'pasa 100 50') and (J['region'].Txt = '0,0,400,300') and Es(Nota.Txt, SN_DESKTOP_HOVER_FMT) and
    Nota.Trae('(100,50)'), Dice([ArgsDelNodo(R), J['region'].Txt, Copy(Nota.Txt, 1, 80)]));
  R := Gesto(Srv, 'hover', ['x', '100', 'y', '50', 'region', '500,400,200,100']);
  J := TJson.De(R);
  Nota := J['hoverNote'];
  Check('R4 hover con una region que no lo contiene: DESK-035 con sus pixeles del escritorio (100,50)',
    (ArgsDelNodo(R) = 'pasa 100 50') and (J['region'].Txt = '500,400,200,100') and
    Es(Nota.Txt, SN_DESKTOP_HOVER_FUERA_FMT) and Nota.Trae('(100,50)') and not J.Trae('gestureNote'),
    Dice([J['region'].Txt, Copy(Nota.Txt, 1, 100), J['gestureNote'].Txt]));
  R := Gesto(Srv, 'tap', ['x', '600', 'y', '300', 'window', 'Grande']);
  var R2 := Gesto(Srv, 'overview', ['region', '0,0,100,100']);
  Check('R5 window con tap y region con overview: DESK-004, y el nodo no corre', Abre(R, SR_ADBLINUX_CROP_ONLY_SHOT) and
    (ArgsDelNodo(R) = '') and Abre(R2, SR_ADBLINUX_CROP_ONLY_SHOT) and (ArgsDelNodo(R2) = ''),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  J := TJson.De(Gesto(Srv, 'tap', ['x', '600', 'y', '300']));
  var J2 := TJson.De(Gesto(Srv, 'screenshot', []));
  Check('R6 windowsNote: el tap trae "windows" sin su nota; screenshot la trae (DESK-006/007)',
    (Length(J['windows'].Lista) = 2) and not J.Trae('windowsNote') and (Length(J2['windows'].Lista) = 2) and
    (Es(J2['windowsNote'].Txt, SN_DESKTOP_WINDOWS_WIN) or Es(J2['windowsNote'].Txt, SN_DESKTOP_WINDOWS_LINUX)),
    Dice([Junta(Ordena(J.Textos)), Copy(J2['windowsNote'].Txt, 1, 80)]));
  R := Llama('delphi_desktop', ['command', 'tap', 'profile', PROFILE, 'project', Dproj, 'x', '600', 'y', '300', 'inline',
    True], 240);
  J := TJson.De(R);
  Nota := J['inlineNote'];
  Check('R7 en linea sin out=: CAPT-001 corta + CAPT-016, sin "measure x,y"; frameNote con "never divide"',
    Es(Nota.Txt, SN_CAPTURE_INLINE_NOTE_FMT) and Es(Nota.Txt, SN_CAPTURE_TEMPORAL_CONSUMIDO) and
    not Nota.Trae('measure x,y') and Es(J['frameNote'].Txt, SN_CAPTURE_FRAME_NOTE) and J['frameNote'].Trae('never divide'),
    Dice([Nota.Txt, Copy(J['frameNote'].Txt, 1, 200)]));
  R := Llama('delphi_desktop', ['command', 'tap', 'profile', PROFILE, 'project', Dproj, 'x', '600', 'y', '300', 'inline', True,
    'out', Base + '\mia.png'], 240);
  J := TJson.De(R);
  Nota := J['inlineNote'];
  Check('R8 en linea con out=: CAPT-017 y nada de CAPT-016', Es(Nota.Txt, SN_CAPTURE_INLINE_NOTE_FMT) and
    Es(Nota.Txt, SN_CAPTURE_OUT_SE_QUEDA) and not Es(Nota.Txt, SN_CAPTURE_TEMPORAL_CONSUMIDO), Nota.Txt);
  J := TJson.De(Gesto(Srv, 'tap', ['x', '600', 'y', '300']));
  Check('R9 control: un tap sin region trae la captura entera', not J.Trae('region') and not J.Trae('origin') and
    J['frame'].Txt.StartsWith('1280x720@1280x720+0+0') and not J.Trae('gestureNote'),
    Dice([J['frame'].Txt, Junta(Ordena(J.Textos))]));
  if Existe(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('region_gesto_1294', 'delphi_desktop: region en los gestos y notas de captura mas cortas 1.29.4', TRegionGesto1294);

end.
