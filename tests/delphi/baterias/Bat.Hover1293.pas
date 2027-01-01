unit Bat.Hover1293;

{ D20 de la 1.29.3 (caso de campo, 17-nov): buscando un boton de una botonera en el Fedora, un agente pulso tres
  vecinos -cada uno abrio un dialogo modal- porque el tooltip que dice que boton es solo se ve DESPUES de pulsar.
  Ahora command=hover lleva el puntero a x,y SIN pulsar (la orden "pasa" del nodo, NodeProtocolo.inc) y la respuesta
  es un recorte 1:1 alrededor del puntero -no la captura entera de un 3440, que llenaba el contexto-, con entera cada
  ventana de "windows" que toca el recuadro y cabe en el (el tooltip de FMX en Linux es una ventana propia), y una
  nota que dice donde quedo el puntero en ese recorte.

  Sin PAServer: el paclient falso corre el lanzador real sobre un "nodo" de mentira que repite sus argumentos (linea
  con etiqueta, como test_rueda_1293), dice CAPTURE= y lista dos ventanas: una grande (0,0,1280,720) y un "tooltip"
  (1000,330,165,59).

    H0 el contrato: command anuncia hover (ROJO contra produccion: no hay)
    H1 hover sin y: DESK-013 que nombra hover, y el nodo NO corre
    H2 hover x=100 y=50: el nodo recibe "pasa 100 50"; recorte 0,0,580,210 (el recuadro 640x240 ajustado al lienzo),
       origen 0,0, su frame y la nota DESK-034 con el puntero en (100,50) del recorte; "windows" entera
    H3 hover x=600 y=300: el recuadro 440,220 640x240 crece hasta el "tooltip" que lo toca y cabe (725 de ancho); la
       ventana grande, que no cabe, no lo agranda; el puntero en (160,80) del recorte
    H4 con frame, x,y son de la imagen que se miro: 300,150 de 640x360 -> "pasa 600 300" y el mismo recorte de H3
    H5 clicks con hover: DESK-025, y el nodo NO corre
    H6 double-tap sin x: DESK-013 ya dice "double-tap" (decia "tap")
    H7 control: un tap sigue trayendo la captura entera (sin region ni hoverNote)

  De tests\python\test_hover_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

const
  PROFILE = 'hover1293';
  NOMBRE = 'NodoHover';

type
  THover1293 = class(TPrueba)
  strict private
    Dproj: string;
    function Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const): string;
    function ArgsDelNodo(const R: string): string;
  public
    procedure Mide; override;
  end;

function THover1293.Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const): string;
begin
  var A := Obj(['command', Cmd, 'profile', PROFILE, 'project', Dproj, 'inline', False, 'out', Base + '\g.png']);
  Anade(A, Extra);
  Result := Srv.Call('delphi_desktop', A, 240);
end;

{ Lo que el nodo de mentira recibio, de su linea ARGS: en la respuesta ('' si el nodo no corrio). }
function THover1293.ArgsDelNodo(const R: string): string;
begin
  for var Linea in Lineas(R.Replace('\n', #10).Replace('\r', #10)) do
  begin
    if Linea.Contains('ARGS:') then
      Exit(((EnDos(Linea, 'ARGS:')[1]).Split(['"'])[0]).Trim);
  end;
  Result := '';
end;

procedure THover1293.Mide;
begin
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
  var Prjdir := Base + '\proj';
  Dproj := Prjdir + '\' + NOMBRE + '.dproj';
  var Deploy := Scratch + '\' + NOMBRE;
  // donde el servidor la pide (medido en test_escritorio_tamano_1293)
  var Captura := Deploy + '\captura.png';
  var Recuerdo := EscritorioVisto(PROFILE);
  // el recuadro del puntero: las locales de RecuadroDelPuntero (Mcp.Tools.Desktop), leidas del fuente (estaban a mano en lo
  // esperado: 580,210, 440,220,725,240 y 160,80). El puntero queda a IZQUIERDA,ARRIBA de su esquina
  var Izquierda := EnteroDelFuente('Server/Mcp.Tools.Desktop.pas', 'IZQUIERDA');
  var Arriba := EnteroDelFuente('Server/Mcp.Tools.Desktop.pas', 'ARRIBA');
  var Ancho := EnteroDelFuente('Server/Mcp.Tools.Desktop.pas', 'ANCHO');
  var Alto := EnteroDelFuente('Server/Mcp.Tools.Desktop.pas', 'ALTO');
  // H2 (100,50): el recuadro se sale por arriba y por la izquierda y se ajusta al lienzo, sin llegar al tooltip
  // (1000,330,165,59); H3 (600,300): cabe en el lienzo y crece SOLO a la derecha, hasta el tooltip, que cabe en el, y la
  // grande (1280x720) no. Si las locales cambian tanto que eso deja de ser verdad, H2/H3 no medirian lo que dicen
  var NOCabeLAGrande := (1280 > Ancho) or (720 > Alto);
  var H2Vale := (100 < Izquierda) and (50 < Arriba) and (100 - Izquierda + Ancho <= 1000) and (50 - Arriba + Alto <= 720) and
    NOCabeLAGrande;
  var H3Vale := (Izquierda <= 600) and (Arriba <= 300) and (1000 < 600 - Izquierda + Ancho) and
    (600 - Izquierda + Ancho < 1000 + 165) and (165 <= Ancho) and (300 - Arriba <= 330) and
    (330 + 59 <= 300 - Arriba + Alto) and (300 - Arriba + Alto <= 720) and NOCabeLAGrande;
  var RegionH2 := Format('0,0,%d,%d', [100 - Izquierda + Ancho, 50 - Arriba + Alto]);
  var RegionH3 := Format('%d,%d,%d,%d', [600 - Izquierda, 300 - Arriba, (1000 + 165) - (600 - Izquierda), Alto]);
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
  var CmdDesc := D['inputSchema']['properties']['command']['description'];
  Check('H0 el contrato: command anuncia hover (ROJO: no hay)', CmdDesc.Trae('| hover ('), Copy(CmdDesc.Txt, 1, 200));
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
  R := Gesto(Srv, 'hover', ['x', '100']);
  Check('H1 hover sin y: DESK-013 que nombra hover, y el nodo no corre', Abre(R, SR_DESKTOP_NEEDXY_FMT) and
    R.Contains(TrozoDeFormato(SR_DESKTOP_NEEDXY_FMT, 0, ['hover'])) and (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  R := Gesto(Srv, 'hover', ['x', '100', 'y', '50']);
  var J := TJson.De(R);
  var Nota := J['hoverNote'];
  var Lados := RegionH2.Split([',']);
  Check(Format('H2 hover 100,50: "pasa 100 50", recorte %s con su origen y su frame, y el puntero en (100,50)', [RegionH2]),
    H2Vale and (ArgsDelNodo(R) = 'pasa 100 50') and (J['region'].Txt = RegionH2) and MismoJson(J['origin'], Dic(['x', 0, 'y', 0])) and
    J['frame'].Txt.StartsWith(Format('%sx%s@%sx%s+0+0', [Lados[2], Lados[3], Lados[2], Lados[3]])) and
    Abre(Nota.Txt, SN_DESKTOP_HOVER_FMT) and Nota.Trae(TrozoDeFormato(SN_DESKTOP_HOVER_FMT, 0,
    [IntToStr(100), IntToStr(50)])) and (Length(J['windows'].Lista) = 2),
    Dice([H2Vale, ArgsDelNodo(R), J['region'].Txt, J['origin'].Txt, J['frame'].Txt, Copy(Nota.Txt, 1, 80),
    Length(J['windows'].Lista)]));
  R := Gesto(Srv, 'hover', ['x', '600', 'y', '300']);
  J := TJson.De(R);
  Check(Format('H3 hover 600,300: el recuadro crece hasta el tooltip que lo toca (%s); la grande no; el puntero en (%d,%d)',
    [RegionH3, Izquierda, Arriba]), H3Vale and (ArgsDelNodo(R) = 'pasa 600 300') and (J['region'].Txt = RegionH3) and
    J['hoverNote'].Trae(TrozoDeFormato(SN_DESKTOP_HOVER_FMT, 0, [IntToStr(Izquierda), IntToStr(Arriba)])),
    Dice([H3Vale, ArgsDelNodo(R), J['region'].Txt, Copy(J['hoverNote'].Txt, 1, 80)]));
  R := Gesto(Srv, 'hover', ['x', '300', 'y', '150', 'frame', '640x360@1280x720+0+0']);
  J := TJson.De(R);
  Check('H4 con frame: 300,150 de 640x360 -> "pasa 600 300" y el recorte de H3', (ArgsDelNodo(R) = 'pasa 600 300') and
    (J['region'].Txt = RegionH3), Dice([ArgsDelNodo(R), J['region'].Txt]));
  R := Gesto(Srv, 'hover', ['x', '10', 'y', '20', 'clicks', '3']);
  Check('H5 clicks con hover: DESK-025 que lo nombra, y el nodo no corre', Abre(R, SR_DESKTOP_NO_VA_CON_COMANDO_FMT) and
    R.Contains('"clicks"') and (ArgsDelNodo(R) = ''), Copy(R, 1, 300));
  R := Gesto(Srv, 'double-tap', ['y', '20']);
  Check('H6 double-tap sin x: DESK-013 dice "double-tap needs" (decia "tap")', Abre(R, SR_DESKTOP_NEEDXY_FMT) and
    R.Contains(TrozoDeFormato(SR_DESKTOP_NEEDXY_FMT, 0, ['double-tap'])), Copy(R, 1, 200));
  R := Gesto(Srv, 'tap', ['x', '600', 'y', '300']);
  J := TJson.De(R);
  Check('H7 control: un tap trae la captura entera, sin region ni hoverNote', (ArgsDelNodo(R) = '600 300') and
    not J.Trae('region') and not J.Trae('hoverNote') and J['frame'].Txt.StartsWith('1280x720@1280x720+0+0'),
    Dice([ArgsDelNodo(R), J['frame'].Txt, Junta(Ordena(J.Textos))]));
  if Existe(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('hover_1293', 'delphi_desktop pasa por encima sin pulsar 1.29.3 (D20)', THover1293);

end.
