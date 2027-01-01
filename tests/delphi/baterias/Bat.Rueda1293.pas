unit Bat.Rueda1293;

{ D19 de la 1.29.3 (caso de campo, 17-nov): un agente no podia recorrer una lista larga del escritorio del Fedora -
  delphi_desktop no tenia rueda y el pulgar de la barra, a escala 37 %, eran 5-6 px que su drag no acertaba. Ahora
  command=scroll gira la rueda "clicks" muescas en x,y (positivo abajo, negativo arriba): el servidor compone la orden
  del nodo (NODO_ORDEN_RUEDA, NodeProtocolo.inc) con las muescas validadas contra el tope del protocolo, y el nodo la
  gira en su escritorio (SendInput en Windows, ei_device_scroll_discrete en Linux).

  Sin PAServer: el paclient falso corre el lanzador real sobre un "nodo" de mentira que esta bateria compila y que
  REPITE los argumentos que recibe (menos la clave) en una linea ARGS:, y dice CAPTURE= como el de verdad. La linea
  lleva etiqueta: de un gesto que salio bien, el servidor quita las del nodo que no la llevan (SalidaParaElAgente).

    R0 el contrato: delphi_desktop anuncia scroll y el parametro clicks, entero CON SIGNO: sin el minimum 0 que llevan
       los demas (un cliente que valida no mandaria -2), y x lo sigue llevando (ROJO contra produccion: no hay)
    R1 sin clicks, con 0, con 51 y con -51, y sin x: DESK-033 con el tope, y el nodo NO corre
    R2 scroll x=10 y=20 clicks=3: el nodo recibe "rueda 10 20 3" y la respuesta trae su captura (frame)
    R3 clicks=-2: "rueda 10 20 -2" (arriba)
    R4 con frame, x,y son de la imagen que se miro: 640x360 de 1280x720 -> "rueda 20 40 3"
    R5 clicks con tap y tox con scroll: DESK-025, y el nodo NO corre
    R6 control: tap sigue mandando "x y" sin orden, y drag su "arrastra" (PuntoDelGesto, el helper nuevo)
    R8 drag con holdms y via (1.38; Fable, 26-nov-2026: ir a un tope y volver sin soltar): detras de los dos puntos, la
       espera y los de paso, convertidos por el frame; mal escritos, CAPT-020 / CAPT-021, y el nodo NO corre

  De tests\python\test_rueda_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

const
  PROFILE = 'rueda1293';
  NOMBRE = 'NodoRueda';

type
  TRueda1293 = class(TPrueba)
  strict private
    Dproj: string;
    function Gesto(const Srv: TCliente; const Cmd: string; Extra: TJson): string;
    function ArgsDelNodo(const R: string): string;
  public
    procedure Mide; override;
  end;

function TRueda1293.Gesto(const Srv: TCliente; const Cmd: string; Extra: TJson): string;
begin
  Result := Srv.Call('delphi_desktop', Con(Dic(['command', Cmd, 'profile', PROFILE, 'project', Dproj, 'inline', False, 'out',
    Base + '\g.png']), Extra), 240);
end;

{ Lo que el nodo de mentira recibio, de su linea ARGS: en la respuesta ('' si el nodo no corrio). }
function TRueda1293.ArgsDelNodo(const R: string): string;
begin
  for var Linea in Lineas(R.Replace('\n', #10).Replace('\r', #10)) do
  begin
    if Linea.Contains('ARGS:') then
      Exit(((EnDos(Linea, 'ARGS:')[1]).Split(['"'])[0]).Trim);
  end;
  Result := '';
end;

procedure TRueda1293.Mide;
begin
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // un perfil SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
  var Prjdir := Base + '\proj';
  Dproj := Prjdir + '\' + NOMBRE + '.dproj';
  var Deploy := Scratch + '\' + NOMBRE;
  // donde el servidor la pide (medido en test_escritorio_tamano_1293)
  var Captura := Deploy + '\captura.png';
  var Recuerdo := EscritorioVisto(PROFILE);
  // el tope de las muescas: NODO_RUEDA_MAX del protocolo del nodo, leido del fuente (estaba a mano: 50 y 51)
  var RuedaMAX := EnteroDelFuente('DesktopNode/NodeProtocolo.inc', 'NODO_RUEDA_MAX');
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
  var Props := D['inputSchema']['properties'];
  Check('R0 el contrato: scroll en command, clicks entero sin minimum y x con su minimum 0 (ROJO: no hay)',
    Props['command']['description'].Trae('scroll') and (Props['clicks']['type'].Txt = 'integer') and
    not Props['clicks'].Trae('minimum') and (Props['x']['minimum'].Num = 0),
    Dice([Props['clicks'].Txt, Props['x']['minimum'].Txt]));
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
  Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
  Escribe(Prjdir + '\' + NOMBRE + '.dpr', Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'var'#10'  I: ' +
      'Integer;'#10'  S: string;'#10#10'begin'#10'  S := '''';'#10'  for I := 2 to ParamCount do'#10'    S := S + '' '' ' +
      '+ ParamStr(I);'#10'  Writeln(''[NODE-990] ARGS:'' + S);'#10'  Writeln(''CAPTURE=/tmp/captura.png'');'#10'end.'#10,
    [NOMBRE])));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
  var Salida := B['output'];
  Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
    Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
  CreaCarpeta(Deploy);
  CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
  EscribeCrudo(Captura, UnPng(1280, 720));
  var LosNombreLeido1: TArray<string> := ['sin clicks', 'clicks=0', Format('clicks=%d', [RuedaMAX + 1]),
    Format('clicks=%d', [-(RuedaMAX + 1)]), 'sin x'];
  var LosExtra1: TArray<TJson> := [Dic(['x', '10', 'y', '20']), Dic(['x', '10', 'y', '20', 'clicks', '0']),
    Dic(['x', '10', 'y', '20', 'clicks', IntToStr(RuedaMAX + 1)]),
    Dic(['x', '10', 'y', '20', 'clicks', IntToStr(-(RuedaMAX + 1))]), Dic(['y', '20', 'clicks', '3'])];
  for var N1 := 0 to 4 do
  begin
    var NombreLeido := LosNombreLeido1[N1];
    var Extra := LosExtra1[N1];
    R := Gesto(Srv, 'scroll', Extra);
    Check(Format('R1 %s: DESK-033 con el tope (%d), y el nodo no corre', [NombreLeido, RuedaMAX]),
      Abre(R, SR_DESKTOP_SCROLL_NEED_FMT) and R.Contains(TrozoDeFormato(SR_DESKTOP_SCROLL_NEED_FMT, 0,
      [IntToStr(RuedaMAX), IntToStr(RuedaMAX)])) and (ArgsDelNodo(R) = '') and not R.Contains('"ran"'), Copy(R, 1, 300));
  end;
  R := Gesto(Srv, 'scroll', Dic(['x', '10', 'y', '20', 'clicks', '3']));
  var J := TJson.De(R);
  Check('R2 scroll x=10 y=20 clicks=3: el nodo recibe "rueda 10 20 3" y vuelve su captura',
    (ArgsDelNodo(R) = 'rueda 10 20 3') and J['ran'].Si and J['frame'].Txt.StartsWith('1280x720'),
    Dice([ArgsDelNodo(R), Copy(R, 1, 400)]));
  R := Gesto(Srv, 'scroll', Dic(['x', '10', 'y', '20', 'clicks', '-2']));
  Check('R3 clicks=-2: "rueda 10 20 -2"', ArgsDelNodo(R) = 'rueda 10 20 -2', Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'scroll', Dic(['x', 10, 'y', 20, 'clicks', -2]));
  Check('R3b ...y como numeros JSON, lo que manda un cliente que sigue el esquema: "rueda 10 20 -2"',
    ArgsDelNodo(R) = 'rueda 10 20 -2', Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'scroll', Dic(['x', '10', 'y', '20', 'clicks', '3', 'frame', '640x360@1280x720+0+0']));
  Check('R4 con frame: 640x360 de 1280x720 -> "rueda 20 40 3"', ArgsDelNodo(R) = 'rueda 20 40 3',
    Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'tap', Dic(['x', '10', 'y', '20', 'clicks', '3']));
  Check('R5 clicks con tap: DESK-025 que lo nombra, y el nodo no corre', Abre(R, SR_DESKTOP_NO_VA_CON_COMANDO_FMT) and
    R.Contains('"clicks"') and (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  R := Gesto(Srv, 'scroll', Dic(['x', '10', 'y', '20', 'clicks', '3', 'tox', '5']));
  Check('R5b tox con scroll: DESK-025, y el nodo no corre', Abre(R, SR_DESKTOP_NO_VA_CON_COMANDO_FMT) and
    R.Contains('"tox"') and (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  R := Gesto(Srv, 'tap', Dic(['x', '10', 'y', '20', 'frame', '640x360@1280x720+0+0']));
  Check('R6 control: tap con frame sigue mandando "20 40", sin orden', ArgsDelNodo(R) = '20 40',
    Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'drag', Dic(['x', '10', 'y', '20', 'tox', '30', 'toy', '40', 'frame', '640x360@1280x720+0+0']));
  Check('R6b control: drag con frame, "arrastra 20 40 60 80"', ArgsDelNodo(R) = 'arrastra 20 40 60 80',
    Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'drag', Dic(['x', '10', 'y', '20', 'tox', '30', 'toy', '40', 'holdms', 600, 'via', '50,60;70,80']));
  Check('R8 drag holdms y via: "arrastra 10 20 30 40 600 50 60 70 80"',
    ArgsDelNodo(R) = 'arrastra 10 20 30 40 600 50 60 70 80', Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'drag', Dic(['x', '10', 'y', '20', 'tox', '30', 'toy', '40', 'via', '50,60', 'frame',
    '640x360@1280x720+0+0']));
  Check('R8 ...solo via, con frame: espera 0 (la de siempre) y el punto convertido',
    ArgsDelNodo(R) = 'arrastra 20 40 60 80 0 100 120', Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'drag', Dic(['x', '10', 'y', '20', 'tox', '30', 'toy', '40', 'holdms', '900']));
  Check('R8 ...y solo holdms', ArgsDelNodo(R) = 'arrastra 10 20 30 40 900', Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'drag', Dic(['x', '10', 'y', '20', 'tox', '30', 'toy', '40', 'via', '50']));
  Check('R8 via mal escrito: CAPT-020, y el nodo no corre', Abre(R, SR_CAPTURE_VIA_FMT) and (ArgsDelNodo(R) = ''),
    Copy(R, 1, 300));
  R := Gesto(Srv, 'drag', Dic(['x', '10', 'y', '20', 'tox', '30', 'toy', '40', 'holdms', '5001']));
  Check('R8 holdms por encima del tope: CAPT-021, y el nodo no corre', Abre(R, SR_CAPTURE_HOLDMS_FMT) and
    (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  R := Gesto(Srv, 'tap', Dic(['x', '10', 'y', '20', 'via', '1,1']));
  Check('R8 via con tap: DESK-025, y el nodo no corre', Abre(R, SR_DESKTOP_NO_VA_CON_COMANDO_FMT) and R.Contains('"via"') and
    (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  // revisor del paisaje de la 1.29.3: un [NumeroComoTexto] pasa por LA regla del entero del binder (MotivoEntero) y llega
  // canonico. Cada tool lo leia con StrToIntDef: 10.0 (entero para JSON Schema y para esa regla) era -1
  R := Gesto(Srv, 'tap', Dic(['x', 10.0, 'y', 20]));
  Check('R7 tap x=10.0 (un numero JSON entero): el nodo recibe "10 20" (ROJO sin el arreglo: "-1 20")',
    ArgsDelNodo(R) = '10 20', Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'scroll', Dic(['x', 10, 'y', 20, 'clicks', 2.0]));
  Check('R7b scroll clicks=2.0: "rueda 10 20 2" (ROJO sin el arreglo: DESK-033)', ArgsDelNodo(R) = 'rueda 10 20 2',
    Dice([ArgsDelNodo(R), Copy(R, 1, 300)]));
  R := Gesto(Srv, 'tap', Dic(['x', '-5', 'y', '20']));
  Check('R7c tap x=-5: la regla del entero lo niega (sin signo: minimum 0) y el nodo no corre (ROJO sin el arreglo: el ' +
      'nodo recibia "-5 20")', Es(R, SR_SYS_PARAM_VALUE_FMT) and R.Replace('\"', '"').Contains('"x"') and
    (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  R := Gesto(Srv, 'scroll', Dic(['x', '10', 'y', '20', 'clicks', 2.5]));
  Check('R7d clicks=2.5 no es entero: la regla lo niega por su nombre y el nodo no corre (sin el arreglo: DESK-033, que ' +
      'pedia "clicks" como si no estuviera)', Es(R, SR_SYS_PARAM_VALUE_FMT) and (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  if Existe(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('rueda_1293', 'delphi_desktop gira la rueda 1.29.3 (D19)', TRueda1293);

end.
