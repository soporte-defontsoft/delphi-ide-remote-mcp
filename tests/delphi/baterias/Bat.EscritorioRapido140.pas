unit Bat.EscritorioRapido140;

{ Q2 de la 1.40: delphi_desktop mas rapido - lo que hace el SERVIDOR con un destino Linux.

  Sin PAServer ni escritorio: el paclient falso (tests/python/paclient_stub.py) corre el lanzador real sobre un "nodo" de
  mentira (un programa de consola que apunta los argumentos que recibe y deja una imagen que ya estaba hecha), puesto en
  node\ con el nombre del de Linux. Por eso lleva _nodo_de_escritorio en la scratch: ese nodo no mueve nada.

    E1  la primera llamada sube el nodo, el lanzador que reside a su lado y el sello de los DOS
    E2  las demas no suben el lanzador (3 MB por gesto): el .job y un guion fijo; y la salida y la imagen bajan en un
        solo viaje (ROJO en la 1.39.0: McpRunJob entero cada vez, y dos --get como poco)
    E3  la captura que el agente ve entera se le pide al nodo YA reducida a su maxwidth, y el frame es del escritorio
    E4  sin maxwidth, al ancho de la casa y sin pasar de su superficie, que es lo que cuesta a un modelo
    E5  region=: el trozo se le pide al nodo, y viaja solo el (ROJO en la 1.40.0-r1: la pantalla entera, para recortarla
        aqui); con out=, a toda su resolucion. E5b window=: lo mismo, por su titulo. E5c lo que el nodo no puede recortar
        (la ventana no esta, la region cae fuera) llega entero y lo dice el servidor, como siempre
    E6  out=: entera, el fichero es del agente; E7 hover: entera (el recorte del puntero); con region=, su trozo
    E8  un gesto medido sobre la imagen reducida cae en su pixel del escritorio
    E9  status corre el nodo sin orden: cuenta tambien las manos
    E10 el residente no esta en el destino: se vuelve a subir a su sitio, la captura sale y el nodo corre UNA vez; y la
        siguiente ya lo encuentra
    E11 paclient se corta mientras el lanzador espera: el trabajo corrio, y no se dice que no se pudo mandar
    E12 el destino se limpia, sin hacer esperar a quien pidio la captura
    E14 un gesto medido sobre una ventana (su frame) la devuelve otra vez: se le pide al nodo (--mismo=), y si el nodo
        manda la pantalla entera porque algo cambio fuera, se dice (ROJO en la 1.40.0-r2: siempre entera); key y un type
        sin x,y lo aceptan (key contestaba CAPT-019); con out= o inline=false, entera
    E15 lo que se teclea sin frame devuelve la ventana del foco (--mismo=foco)
    E13 mientras OTRO compila, una captura no espera a que acabe (ROJO en la 1.40.0-r2: se colocaba en la casa del
        servidor con el cerrojo de escritura, que el build tiene de principio a fin)

  De tests\python\test_escritorio_rapido_140.py. }

interface

implementation

uses
  System.Math, Bat.Maquina, System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PERFIL = 'rapido140';

type
  { Una llamada: lo que dice, sus imagenes (las medidas), lo que se le mando a paclient y los argumentos con los que corrio el nodo, una
    lista por vez. }
  TPedida = record
    Dice: string;
    J: TJson;
    Medidas: string; // '1280x536', una por imagen
    Viajes: TArray<string>;
    Ordenes: TArray<string>; // cada una, con sus argumentos separados por |
    function Orden: string;  // la unica; '(n veces)' si no corrio una
    function Uno(I: Integer): string; // un argumento de la unica; negativo, desde el final
    function Subidas: TArray<string>;
  end;
  TEscritorioRapido140 = class(TPrueba)
  strict private
    Serverdir, Scratch, Alli, Registro: string;
    Env: TArray<string>;
    Frame, Fv: string;
    function Pide(const AMas: array of const): TPedida;
    procedure ElNodoFalso;
    procedure LosViajes;
    procedure LosTrozos;
    procedure LosGestos;
    procedure ElMismoTrozo;
    procedure ElResidente;
    procedure ConUnBuildAjeno;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

const
  W = 3440;
  H = 1440;
  ENTERA = '1280x536@3440x1440+0+0/3440x1440';
  MIO = '--mismo=100 100 800 600';

function TEscritorioRapido140.SitioDelExe: string;
begin
  Result := 'server';
end;

function LineasDe(const AFichero: string): TArray<string>;
begin
  Result := Lineas(TalCual(AFichero).TrimRight([#10, #13]));
  if not TFile.Exists(AFichero) then
    Result := nil;
end;

function TPedida.Orden: string;
begin
  Result := if Length(Ordenes) = 1 then Ordenes[0] else Format('(%d veces)', [Length(Ordenes)]);
end;

function TPedida.Uno(I: Integer): string;
begin
  var Suyos := Orden.Split(['|']);
  if I < 0 then
    I := Length(Suyos) + I;
  Result := if (I >= 0) and (I < Length(Suyos)) then Suyos[I] else '';
end;

function TPedida.Subidas: TArray<string>;
begin
  Result := LosQue(Viajes, function(const V: string): Boolean
    begin
      Result := V.Contains('--put=');
    end);
end;

function TEscritorioRapido140.Pide(const AMas: array of const): TPedida;
begin
  var DelNodo := Alli + '\nodo.log';
  var A := Length(LineasDe(Registro));
  var N := Length(Lineas(TalCual(DelNodo)));
  var M := Mensaje('delphi_desktop', Con(Dic(['command', 'screenshot', 'profile', PERFIL]), AMas), 120);
  Result.Dice := TextoDe(M);
  Result.J := TJson.De(Result.Dice);
  Result.Medidas := '';
  for var Imagen in Imagenes(M) do
    Result.Medidas := (Result.Medidas + ' ' + MedidaDelPng(Imagen)).Trim;
  Result.Viajes := Copy(LineasDe(Registro), A);
  Result.Ordenes := Copy(Lineas(TalCual(DelNodo)), N); // (una orden sin argumentos es una linea en blanco: cuenta)
end;

procedure TEscritorioRapido140.ElNodoFalso;
begin
  var Prj := Jaula + '\proj';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'NodoFalso', 'dir', Prj], 120);
  EscribeDos(Prj + '\NodoFalso.dpr', 'program NodoFalso;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  System.SysUtils, System.IOUtils;'#10#10 +
    'var'#10'  Aqui, Todo, Ancho, Trozo, De: string;'#10'  I: Integer;'#10'begin'#10'  Aqui := ExtractFilePath(ParamStr(0));'#10 +
    '  Todo := '''';'#10'  Ancho := '''';'#10'  for I := 2 to ParamCount do'#10'  begin'#10'    if I > 2 then'#10 +
    '      Todo := Todo + ''|'';'#10'    Todo := Todo + ParamStr(I);'#10'    if ParamStr(I).StartsWith(''--ancho='') then'#10 +
    '      Ancho := ParamStr(I).Substring(8);'#10 +
    '    if ParamStr(I).StartsWith(''--trozo='') then'#10'      Trozo := ParamStr(I).Substring(8);'#10 +
    '    if ParamStr(I).StartsWith(''--ventana='') then'#10'      Trozo := ''100 100 800 600'';'#10 +
    '    if ParamStr(I).StartsWith(''--mismo='') then'#10'      Trozo := ParamStr(I).Substring(8);'#10 +
    '    if Trozo = ''foco'' then'#10'      Trozo := ''100 100 800 600'';'#10'  end;'#10 +
    // un gesto que cambia algo fuera de donde se midio: entera, y lo que cambio
    '  if Todo.Contains(''--mismo='') and Todo.EndsWith(''fuera'') then'#10'  begin'#10'    Trozo := '''';'#10 +
    '    Writeln(''  CHANGED=9000 0 0 900 900'');'#10'  end;'#10 +
    // como el de verdad: un trozo que cae fuera o una ventana que no esta, la pantalla entera y sin su linea
    '  if Trozo.StartsWith(''9000'') or Todo.Contains(''--ventana=otra'') then'#10'  begin'#10 +
    '    Trozo := '''';'#10'    Ancho := '''';'#10'  end;'#10 +
    '  TFile.AppendAllText(Aqui + ''nodo.log'', Todo + #10);'#10 +
    '  De := Aqui + ''entera.png'';'#10'  if Trozo <> '''' then'#10'    De := Aqui + ''trozo-'' + Ancho + ''.png'''#10 +
    '  else if Ancho <> '''' then'#10'    De := Aqui + ''peq-'' + Ancho + ''.png'';'#10 +
    '  TFile.Copy(De, Aqui + ''captura.png'', True);'#10'  Writeln(''CAPTURE=/x/McpDesktopNode/captura.png'');'#10 +
    '  if (Ancho <> '''') or (Trozo <> '''') then'#10'    Writeln(''  SCREEN=3440 1440'');'#10 +
    '  if Trozo <> '''' then'#10'    Writeln(''  CROP='' + Trozo);'#10'  Writeln(''  1 visible windows:'');'#10 +
    '  Writeln(''  WINDOW 100 100 800 600 La "app'');'#10'end.'#10);
  var B := TJson.De(Llama('delphi_build', ['project', Prj + '\NodoFalso.dproj', 'platform', 'Win64'], 600));
  Check('preparacion: el nodo de mentira compila', B['success'].Si, Dice([Copy(R, 1, 200), B['errors'].Txt]));
  Exige(B['success'].Si, 'sin el nodo de mentira no se sigue: se subiria otro');
  TFile.Copy(RutaReal(B['output'].Txt), Serverdir + '\node\McpDesktopNode', True);
  CreaCarpeta(Alli);
  EscribeCrudo(Alli + '\entera.png', UnPng(W, H));
  EscribeCrudo(Alli + '\peq-300.png', UnPng(300, 126));
  EscribeCrudo(Alli + '\peq-1280.png', UnPng(1280, 536));
  for var Ancho in ['300', '', '1280'] do
    EscribeCrudo(Alli + '\trozo-' + Ancho + '.png', UnPng(200, 100));
  EscribeCrudo(Alli + '\trozo-400.png', UnPng(400, 300));
end;

procedure TEscritorioRapido140.LosViajes;

  function CuantasTraen(const A: TArray<string>; const ATrozo: string): Integer;
  begin
    Result := 0;
    for var V in A do
      if V.Contains(ATrozo) then
        Inc(Result);
  end;

begin
  // ------------------------------------------------------------------ E1, E4
  var P := Pide([]);
  var Sello := string.Join(' ', LineasDe(Alli + '\node.ver')).Trim.ToLower;
  var DeSubir := 0;
  for var S in P.Subidas do
    if Veces(',McpDesktopNode,1,McpRunJob', S) = 1 then
      Inc(DeSubir);
  Check('E1 la primera sube el nodo, su lanzador y el sello de los dos, y trae la captura', (P.J['nodeDeploy'].Txt = 'deployed') and
    P.J['frame'].Hay and (Sello = HuellaDe(Serverdir + '\node\McpDesktopNode') + ' ' + HuellaDe(Serverdir + '\node\McpRunJob')) and
    (DeSubir = 1), Dice([Copy(P.Dice, 1, 300), Sello, Junta(P.Subidas)]));
  Check('E4 sin maxwidth, al ancho de la casa (1280), y el frame es del escritorio', (P.Orden = '--ancho=1280|--pixeles=786432|mira') and
    (P.J['frame'].Txt = ENTERA) and (P.Medidas = '1280x536'), Dice([P.Orden, P.J['frame'].Txt, P.Medidas]));
  // ------------------------------------------------------------------ E2, E3
  P := Pide(['maxwidth', 300]);
  Check('E2 la segunda no sube el lanzador: el .job y el guion (ROJO en la 1.39.0)', (Length(P.Subidas) = 2) and (CuantasTraen(P.Subidas,
    ',McpDesktopNode,5,run-') = 1) and (CuantasTraen(P.Subidas, 'McpRunJob') = 0), Junta(P.Subidas));
  var Gets := LosQue(P.Viajes, function(const V: string): Boolean
    begin
      Result := V.Contains('--get=');
    end);
  Check('E2b la salida y la imagen, en UN viaje (ROJO en la 1.39.0)', (Length(Gets) = 1) and Gets[0].Contains('.out,') and
    Gets[0].Contains('McpDesktopNode/captura.png,'), Junta(Gets));
  Check('E3 maxwidth=300 se le pide al nodo, y la imagen llega tal cual con el frame del escritorio', (P.Orden = '--ancho=300|mira') and
    (P.J['frame'].Txt = '300x126@3440x1440+0+0/3440x1440') and (P.J['inlineScale'].Txt = '0.087') and (P.Medidas = '300x126'), Dice([P.Orden,
    P.J['frame'].Txt, P.J['inlineScale'].Txt, P.Medidas]));
  Frame := P.J['frame'].Txt;
end;

procedure TEscritorioRapido140.LosTrozos;

  function Cerca(const AValor: string; ADe, AMargen: Integer): Boolean;
  begin
    Result := Abs(StrToIntDef(AValor, MaxInt div 2) - ADe) <= AMargen;
  end;

begin
  // ------------------------------------------------------------------ E5, E6, E7
  var P := Pide(['region', '10,20,200,100', 'maxwidth', 300]);
  Check('E5 region=: el trozo se le pide al nodo y llega tal cual, con el frame de siempre (ROJO en la r1)',
    (P.Orden = '--trozo=10 20 200 100|--ancho=300|mira') and (P.J['frame'].Txt = '200x100@200x100+10+20/3440x1440') and
    (P.J['region'].Txt = '10,20,200,100') and (P.J['croppedFrom'].Txt = '3440x1440') and (P.J['inlineScale'].Num = 1) and
    (P.Medidas = '200x100'), Dice([P.Orden, P.J['frame'].Txt, P.J['region'].Txt, P.J['croppedFrom'].Txt, P.J['inlineScale'].Txt, P.Medidas]));
  var Salt := Jaula + '\trozo.png';
  P := Pide(['region', '10,20,200,100', 'out', Salt, 'maxwidth', 300]);
  Check('E5a con out=, sin reducir: el fichero es el trozo a toda su resolucion', (P.Orden = '--trozo=10 20 200 100|mira') and
    (MedidaDelPng(BytesDe(Salt)) = '200x100'), Dice([P.Orden, Copy(P.Dice, 1, 300)]));
  P := Pide(['window', 'la "app', 'maxwidth', 400]);
  Check('E5b window=: por su titulo, comilla incluida, ya recortada y reducida; el frame cubre la ventana (ROJO en la r1)',
    (P.Orden = '--ventana=la %22app|--ancho=400|mira') and (P.J['frame'].Txt = '400x300@800x600+100+100/3440x1440') and
    (P.J['region'].Txt = '100,100,800,600') and (P.J['inlineScale'].Txt = '0.5') and (P.Medidas = '400x300'), Dice([P.Orden,
    P.J['frame'].Txt, Copy(P.Dice, 1, 400)]));
  Fv := P.J['frame'].Txt;
  P := Pide(['window', 'otra', 'maxwidth', 300]);
  Check('E5c la ventana que no esta: el nodo la manda entera y lo dice el servidor', (Length(P.Ordenes) = 1) and Es(P.Dice,
    SR_ADBLINUX_WINDOW_NOMATCH_FMT), Dice([P.Orden, Copy(P.Dice, 1, 300)]));
  P := Pide(['region', '9000,0,50,50', 'maxwidth', 300]);
  Check('E5d la region que cae fuera, igual', (Length(P.Ordenes) = 1) and Es(P.Dice, SN_CAPT_RECORTE_FUERA_CAPTURA_FMT), Dice([P.Orden,
    Copy(P.Dice, 1, 300)]));
  P := Pide(['command', 'tap', 'x', '200', 'y', '150', 'frame', Fv, 'region', '0,0,100,50']);
  Check('E5e un toque medido sobre la ventana reducida cae en su pixel, y su region= tambien se le pide al nodo',
    P.Orden.StartsWith('--trozo=100 100 200 100|--ancho=1280|') and Cerca(P.Uno(-2), 500, 2) and Cerca(P.Uno(-1), 400, 2), Dice([P.Orden,
    Copy(P.Dice, 1, 300)]));
  var Sal := Jaula + '\mia.png';
  P := Pide(['out', Sal, 'maxwidth', 300]);
  Check('E6 out=: entera, y el fichero mide lo que el escritorio', (P.Orden = 'mira') and (MedidaDelPng(BytesDe(Sal)) = '3440x1440') and
    (P.J['frame'].Txt = Frame), Dice([P.Orden, P.J['frame'].Txt, Copy(P.Dice, 1, 200)]));
  P := Pide(['command', 'hover', 'x', '500', 'y', '400', 'maxwidth', 300]);
  Check('E7 hover: entera, que su respuesta es el recorte del puntero', (Length(P.Ordenes) = 1) and not ('|' + P.Orden).Contains('|--') and
    P.Orden.EndsWith('|500|400'), P.Orden);
  P := Pide(['command', 'hover', 'x', '500', 'y', '400', 'region', '10,20,200,100', 'maxwidth', 300]);
  Check('E7b hover con region=: su trozo', P.Orden.StartsWith('--trozo=10 20 200 100|') and P.Orden.EndsWith('|500|400') and
    (P.Medidas = '200x100'), Dice([P.Orden, Copy(P.Dice, 1, 300)]));
  // ------------------------------------------------------------------ E8, E9
  P := Pide(['command', 'tap', 'x', '150', 'y', '63', 'frame', Frame, 'maxwidth', 300]);
  Check('E8 un toque medido sobre la reducida cae en su pixel del escritorio, y la opcion va delante', (P.Uno(0) = '--ancho=300') and
    Cerca(P.Uno(1), 1720, 6) and Cerca(P.Uno(2), 720, 6), P.Orden);
  P := Pide(['command', 'status']);
  Check('E9 status corre el nodo sin orden ni opciones, y no baja la imagen', (Length(P.Ordenes) = 1) and (P.Orden = '') and
    P.J['reachable'].Si and not Alguno(P.Viajes, function(const V: string): Boolean
      begin
        Result := V.Contains('captura.png');
      end), Dice([P.Orden, Junta(P.Viajes), Copy(P.Dice, 1, 200)]));
end;

procedure TEscritorioRapido140.ElMismoTrozo;

  function DeLaVentana(const P: TPedida): Boolean;
  begin
    Result := P.J['frame'].Txt.EndsWith('@800x600+100+100/3440x1440');
  end;

  function Todo_(const P: TPedida): string;
  begin
    Result := Dice([P.Orden, P.J['frame'].Txt, P.J['note'].Txt, Copy(P.Dice, 1, 300)]);
  end;

begin
  // ------------------------------------------------------------------ E14
  var P := Pide(['command', 'tap', 'x', '200', 'y', '150', 'frame', Fv]);
  Check('E14 un toque medido sobre una ventana: se le pide ese trozo otra vez, y su frame es el de la ventana (ROJO en la r2)',
    P.Orden.StartsWith(MIO + '|--ancho-mismo=400|--ancho=1280') and (P.J['region'].Txt = '100,100,800,600') and DeLaVentana(P) and
    Es(P.J['note'].Txt, SN_DESKTOP_EL_MISMO_TROZO), Todo_(P));
  P := Pide(['command', 'type', 'text', 'fuera', 'frame', Fv]);
  Check('E14b un type sin x,y con ese frame, que cambia algo fuera: la pantalla entera, y se dice por que', (P.Uno(0) = MIO) and
    (P.J['frame'].Txt = ENTERA) and Es(P.J['note'].Txt, SN_DESKTOP_CAMBIO_FUERA), Todo_(P));
  P := Pide(['command', 'key', 'code', 'tab', 'frame', Fv]);
  Check('E14c key con el frame de la ventana: vale, y la devuelve (contestaba CAPT-019)', (P.Uno(0) = MIO) and DeLaVentana(P), Todo_(P));
  P := Pide(['command', 'key', 'code', 'tab', 'frame', Fv, 'maxwidth', 300]);
  Check('E14g con maxwidth, el que pide ahora y no el de la imagen en que midio', P.Orden.StartsWith(MIO + '|--ancho=300'), P.Orden);
  P := Pide(['command', 'key', 'code', 'tab', 'frame', Fv.Replace('/3440x1440', '/1920x1080')]);
  Check('E14h una tecla con el frame de OTRO escritorio: se manda, y vuelve el escritorio entero', (P.Uno(0) = '--ancho=1280') and
    (P.J['frame'].Txt = ENTERA), Todo_(P));
  P := Pide(['command', 'key', 'code', 'tab', 'frame', 'uno']);
  Check('E14d key con un frame que no lo es: se niega, y el nodo no corre', (P.Ordenes = nil) and Es(P.Dice, SR_CAPTURE_FRAME_BAD_FMT), Todo_(P));
  P := Pide(['command', 'key', 'code', 'tab']);
  Check('E15 una tecla sin decir sobre que imagen: vuelve la ventana del foco, y se dice (ROJO en la r2: entera)',
    P.Orden.StartsWith('--mismo=foco|--ancho=1280') and DeLaVentana(P) and Es(P.J['note'].Txt, SN_DESKTOP_VENTANA_DEL_FOCO), Todo_(P));
  P := Pide(['command', 'type', 'text', 'hola', 'x', '5', 'y', '6']);
  Check('E15b un type con x,y del escritorio y sin frame: entera, como un toque', (P.Uno(0) = '--ancho=1280') and (P.J['frame'].Txt = ENTERA),
    Todo_(P));
  var Salg := Jaula + '\gesto.png';
  P := Pide(['command', 'tap', 'x', '200', 'y', '150', 'frame', Fv, 'out', Salg]);
  Check('E14e con out=, la captura entera, que es un fichero suyo', (Length(P.Ordenes) = 1) and not ('|' + P.Orden).Contains('|--') and
    (MedidaDelPng(BytesDe(Salg)) = '3440x1440'), Todo_(P));
  P := Pide(['command', 'tap', 'x', '150', 'y', '63', 'frame', Frame]);
  Check('E14f medido sobre la pantalla entera: entera, como siempre', (P.Uno(0) = '--ancho=1280') and (P.J['frame'].Txt = ENTERA) and
    not P.J['note'].Hay, Todo_(P));
end;

procedure TEscritorioRapido140.ElResidente;

  function Sobra: TArray<string>;
  begin
    Result := Ficheros(Alli + '.jobs', '*.out') + Ficheros(Alli, 'run-*');
  end;

begin
  // ------------------------------------------------------------------ E10, E11
  for var F in Ficheros(Alli, 'McpRunJob*') do
    Borra(F);
  var P := Pide(['maxwidth', 300]);
  Check('E10 sin el residente en el destino: se vuelve a subir, sale la captura y el nodo corre UNA vez', P.J['frame'].Hay and
    (Length(P.Ordenes) = 1) and (Length(LosQue(P.Subidas, function(const V: string): Boolean
      begin
        Result := V.Contains(',McpDesktopNode,1,McpRunJob');
      end)) = 1), Dice([Copy(P.Dice, 1, 200), P.Orden, Junta(P.Subidas)]));
  P := Pide(['maxwidth', 300]);
  Check('E10b y la siguiente ya lo encuentra: el .job y el guion, nada mas', P.J['frame'].Hay and (Length(P.Ordenes) = 1) and
    (Length(P.Subidas) = 2), Dice([P.Orden, Junta(P.Subidas)]));
  EscribeCrudo(Scratch + '\_corta_al_volver', 'x');
  P := Pide(['maxwidth', 300]);
  Check('E11 paclient se corta mientras espera: el trabajo corrio y la captura sale, una vez', P.J['frame'].Hay and (Length(P.Ordenes) = 1) and
    not Fallo(P.Dice) and not Existe(Scratch + '\_corta_al_volver'), Dice([Copy(P.Dice, 1, 300), P.Orden]));
  // ------------------------------------------------------------------ E12
  var Fin := Segundos + 20;
  while (Sobra <> nil) and (Segundos < Fin) do
    Sleep(200);
  Check('E12 el destino queda limpio, aunque nadie lo espere', Sobra = nil, Junta(Sobra));
end;

{ E13: una captura mientras otro agente compila algo largo. Por HTTP, que es donde dos agentes trabajan a la vez, y con su workspace. }
procedure TEscritorioRapido140.ConUnBuildAjeno;
var
  Dijo: string;
  Acabo: Double;
begin
  var Lento := Jaula + '\lento';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Lento', 'dir', Lento], 120);
  var Usa: TArray<string> := nil;
  for var K := 0 to 7 do
  begin
    var U := 'ULento' + K.ToString;
    var Declara := '';
    var Cuerpo := '';
    for var N := 0 to 39 do
    begin
      Declara := Declara + Format('procedure P%d(var X: Integer);'#10, [N]);
      Cuerpo := Cuerpo + Format('procedure P%d(var X: Integer);'#10'begin'#10'%send;'#10#10, [N, DupeString('  X := X * 3 + 1;'#10, 1000)]);
    end;
    EscribeDos(Lento + '\' + U + '.pas', 'unit ' + U + ';'#10#10'interface'#10#10 + Declara + #10'implementation'#10#10 + Cuerpo + 'end.'#10);
    Usa := Usa + [Format('  %s in ''%s.pas''', [U, U])];
  end;
  EscribeDos(Lento + '\Lento.dpr', 'program Lento;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10 + string.Join(','#10, Usa) + ';'#10#10'begin'#10 +
    'end.'#10);
  EscribeDos(Serverdir + '\settings.ini', '[Workspace.Rapido]'#10'Token=rapido-140'#10'Roots=' + Jaula + #10'AllowRemoteRun=1'#10 +
    'RemoteHosts=127.0.0.1'#10'DesktopAllowedHosts=*'#10);
  var Puerto := PuertoLibre;
  var Web := ArrancaHttp(Puerto, Env + ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  var Cli: TCliente := Cliente(Puerto, 'rapido-140', 240, 'rapido-140');
  Cli.Call('delphi_desktop', ['command', 'screenshot', 'profile', PERFIL], 120); // el nodo, ya puesto
  var Hilo := EnHilo(procedure
    begin
      var R := Cli.Call('delphi_build', ['project', Lento + '\Lento.dproj', 'platform', 'Win64'], 240);
      Acabo := Segundos;
      Dijo := R;
    end);
  var T0 := Segundos;
  Hilo.Start;
  Sleep(1000);
  var Primera: Double := 0;
  var Bien := False;
  var Capturas: TArray<string> := nil;
  while Hilo.Vivo and (Length(Capturas) < 3) do
  begin
    var A := Segundos;
    var X := Cli.Call('delphi_desktop', ['command', 'screenshot', 'profile', PERFIL, 'maxwidth', 300], 120);
    if Capturas = nil then
    begin
      Primera := Segundos;
      Bien := TJson.De(X)['frame'].Hay;
    end;
    Capturas := Capturas + [Format('%.1f a %.1f %s', [A - T0, Segundos - T0, Copy(X, 1, 200)])];
  end;
  Hilo.Espera(300);
  Check('E13 preparacion: el build ajeno compila y dura', TJson.De(Dijo)['success'].Si and (Acabo - T0 > 2.5), Dice([Format('%.1f s', [Acabo -
    T0]), Copy(Dijo, 1, 300)]));
  Check('E13 una captura a medio build ajeno llega ANTES de que acabe (ROJO en la r2)', (Capturas <> nil) and Bien and
    (Primera < Acabo - 0.3), Format('build %.1f s; %s', [Acabo - T0, Junta(Capturas)]));
  Para(Web);
end;

procedure TEscritorioRapido140.LosGestos;
begin
  LosTrozos;
  ElMismoTrozo;
end;

procedure TEscritorioRapido140.Mide;
begin
  Serverdir := ExtractFileDir(Exe);
  Scratch := Base + '\scratch';
  Alli := Scratch + '\McpDesktopNode';
  Registro := Base + '\stub.log';
  CreaCarpeta(Scratch);
  EscribeCrudo(Scratch + '\_nodo_de_escritorio', 'de mentira: no toca el escritorio');
  var Recuerdo := EscritorioVisto(PERFIL);
  if TFile.Exists(Recuerdo) then
    Borra(Recuerdo);
  var Lanzador := NodoJunto(Serverdir);
  Env := ['DELPHI_MCP_PACLIENT=' + PaclientFalso, 'MCP_STUB_SCRATCH=' + Scratch, 'MCP_STUB_RUNJOB_EXE=' + Lanzador, 'MCP_STUB_LOG=' + Registro,
    'DELPHI_MCP_ALLOW_REMOTE_RUN=1', 'DELPHI_MCP_DESKTOP_HOSTS=*', 'APPDATA=' + AppdataPerfil(Base, PERFIL, '127.0.0.1', 'Linux64'),
    'DELPHI_MCP_REMOTE_HOSTS=127.0.0.1'];
  Arranca(Env, 240, '', '', 'rapido-140');
  // el nodo que se sube es el FALSO: si no compilara, aqui se acaba, que el de verdad no puede llegar a correr
  ElNodoFalso;
  LosViajes;
  LosGestos;
  ElResidente;
  ConUnBuildAjeno;
  Cierra(Srv);
  if TFile.Exists(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('escritorio_rapido_140', 'delphi_desktop mas rapido (1.40)', TEscritorioRapido140);

end.
