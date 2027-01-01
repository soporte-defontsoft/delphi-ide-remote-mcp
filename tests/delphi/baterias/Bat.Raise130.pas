unit Bat.Raise130;

{ 1.30: delphi_desktop command=raise - la ventana cuyo titulo contiene window=, al frente y con el foco.

  El gesto lo hace el nodo (Mld.X11.Subir por EWMH en Linux, Mld.Win.Subir en Windows; medido en vivo en un GNOME
  con Xwayland y en un Windows 11 el 30-nov). Aqui, sin PAServer, lo del SERVIDOR: lo que compone para el nodo, lo
  que niega antes de correrlo y lo que hace con lo que el nodo contesta. El paclient falso corre el lanzador real
  sobre un "nodo" de mentira que repite sus argumentos, dice CAPTURE= y lista dos ventanas (el banco de
  test_region_gesto_1294); con "sube Nadie" contesta lo que el nodo de verdad contesta cuando no hay tal ventana.

    R0 el contrato: command anuncia raise; window lo dice REQUIRED con raise; DESK-011 lo lista
    R1 raise window=Grande: el nodo recibe "sube Grande"; vuelve la captura ENTERA (sin region ni origin), con
       "windows" y sin windowsNote (es un gesto)
    R2 raise sin window: DESK-037, y el nodo NO corre
    R3 raise con x: el parametro que no va (DESK-025), y el nodo no corre
    R4 raise con region y window: DESK-003, y el nodo no corre
    R5 el NOT_FOUND del nodo (NODE-058) va a "error": la llamada fallo
    R6 lo que ya funcionaba: screenshot window=tip recorta a la ventana "Tip" (el juez del titulo, ahora
       TituloCasa, sin distinguir mayusculas), y window= con tap sigue siendo DESK-004
    R7 un titulo con comilla viaja codificado (TextoParaElNodo), nunca tal cual

  De tests\python\test_raise_130.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

const
  PROFILE = 'raise130';
  NOMBRE = 'NodoSube';

type
  TRaise130 = class(TPrueba)
  strict private
    Dproj: string;
    function Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const): string;
    function ArgsDelNodo(const R: string): string;
    function Corrio(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TRaise130.Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const): string;
begin
  var A := Obj(['command', Cmd, 'profile', PROFILE, 'project', Dproj, 'inline', False, 'out', Base + '\g.png']);
  Anade(A, Extra);
  Result := Srv.Call('delphi_desktop', A, 240);
end;

{ Lo que el nodo de mentira recibio, de su linea ARGS: en la respuesta ('' si el nodo no corrio). }
function TRaise130.ArgsDelNodo(const R: string): string;
begin
  for var Linea in Lineas(R.Replace('\n', #10).Replace('\r', #10)) do
  begin
    if Linea.Contains('ARGS:') then
      Exit(((EnDos(Linea, 'ARGS:')[1]).Split(['"'])[0]).Trim);
  end;
  Result := '';
end;

{ Si el nodo de mentira llego a correr: su linea ARGS esta en la respuesta, con o sin argumentos. }
function TRaise130.Corrio(const R: string): Boolean;
begin
  Result := R.Contains('ARGS:');
end;

procedure TRaise130.Mide;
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
  var Props := Primero(Tools.Lista, function(const XLeido: TJson): Boolean
begin
  Result := (XLeido.Debe('name').Txt = 'delphi_desktop');
end)['inputSchema']['properties'];
  var CmdDesc := Props['command']['description'];
  var WinDesc := Props['window']['description'];
  var R := Llama('delphi_desktop', ['command', 'subir', 'profile', PROFILE]);
  Check('R0 el contrato: command anuncia raise, window lo dice REQUIRED con raise, y DESK-011 lo lista',
    CmdDesc.Trae('| raise (') and WinDesc.Trae('raise REQUIRED') and Abre(R, SR_ADBLINUX_CMD) and R.Contains(' raise,'),
    Dice([Copy(CmdDesc.Txt, 1, 120), Cola(WinDesc.Txt, 140), Copy(R, 1, 200)]));
  R := Llama('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
  Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
  Escribe(Prjdir + '\' + NOMBRE + '.dpr', Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'var'#10'  I: ' +
      'Integer;'#10'  S: string;'#10#10'begin'#10'  S := '''';'#10'  for I := 2 to ParamCount do'#10'    S := S + '' '' ' +
      '+ ParamStr(I);'#10'  Writeln(''[NODE-990] ARGS:'' + S);'#10'  if Pos(''sube Nadie'', S) > 0 then'#10'    ' +
      'Writeln(''  [NODE-058 NOT_FOUND] No window has "Nadie" in its title (the list comes with the capture)'');'#10'  ' +
      'Writeln(''CAPTURE=/tmp/captura.png'');'#10'  Writeln(''  2 visible windows:'');'#10'  Writeln(''  WINDOW 0 0 ' +
      '1280 720 Grande'');'#10'  Writeln(''  WINDOW 1000 330 165 59 Tip'');'#10'end.'#10, [NOMBRE])));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
  var Salida := B['output'];
  Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
    Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
  CreaCarpeta(Deploy);
  CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
  EscribeCrudo(Captura, UnPng(1280, 720));
  R := Gesto(Srv, 'raise', ['window', 'Grande']);
  var J := TJson.De(R);
  Check('R1 raise window=Grande: el nodo recibe "sube Grande" y vuelve la captura ENTERA con "windows", sin su nota',
    (ArgsDelNodo(R) = 'sube Grande') and not Fallo(R) and not J.Trae('error') and not J.Trae('region') and
    not J.Trae('origin') and J['frame'].Txt.StartsWith('1280x720@1280x720+0+0') and (Length(J['windows'].Lista) = 2) and
    not J.Trae('windowsNote'), Dice([ArgsDelNodo(R), J['error'].Txt, J['frame'].Txt, Junta(Ordena(J.Textos))]));
  R := Gesto(Srv, 'raise', []);
  Check('R2 raise sin window: DESK-037, y el nodo no corre', Abre(R, SR_DESKTOP_RAISE_NEEDWINDOW) and not Corrio(R),
    Copy(R, 1, 200));
  R := Gesto(Srv, 'raise', ['window', 'Grande', 'x', '10']);
  Check('R3 raise con x: el parametro que no va, y el nodo no corre', Abre(R, SR_DESKTOP_NO_VA_CON_COMANDO_FMT) and
    R.Contains('"x"') and not Corrio(R), Copy(R, 1, 240));
  R := Gesto(Srv, 'raise', ['window', 'Grande', 'region', '0,0,100,100']);
  Check('R4 raise con region: DESK-003 (window ya es la ventana que se sube), y el nodo no corre',
    Abre(R, SR_ADBLINUX_REGION_OR_WINDOW) and not Corrio(R), Copy(R, 1, 200));
  R := Gesto(Srv, 'raise', ['window', 'Nadie']);
  J := TJson.De(R);
  Check('R5 el NOT_FOUND del nodo (NODE-058) va a "error": la llamada fallo', ArgsDelNodo(R).StartsWith('sube Nadie') and
    J['error'].Txt.StartsWith('[NODE-058 NOT_FOUND]') and Fallo(R), Dice([ArgsDelNodo(R), J['error'].Txt, Copy(R, 1, 200)]));
  J := TJson.De(Gesto(Srv, 'screenshot', ['window', 'tip']));
  var R2 := Gesto(Srv, 'tap', ['x', '1', 'y', '1', 'window', 'Grande']);
  Check('R6 lo que ya funcionaba: screenshot window=tip recorta a "Tip" (sin mayusculas), y window con tap: DESK-004',
    MismoJson(J['origin'], Dic(['x', 1000, 'y', 330])) and J['frame'].Txt.StartsWith('165x59@') and
    Abre(R2, SR_ADBLINUX_CROP_ONLY_SHOT) and not Corrio(R2), Dice([J['origin'].Txt, J['frame'].Txt, Copy(R2, 1, 200)]));
  // la salida del nodo, ya leida del JSON: en el texto crudo la comilla llega escapada
  J := TJson.De(Gesto(Srv, 'raise', ['window', 'Gran"de 50%']));
  var Recibido := string.Join('', Cada(LosQue(Lineas(J['nodeOutput'].Txt), function(const L: string): Boolean
begin
  Result := L.Contains('ARGS:');
end), function(L: string): string
begin
  Result := (EnDos(L, 'ARGS:')[1]).Trim;
end));
  Check('R7 un titulo con comilla y % viaja codificado (%22, %25), nunca tal cual', Recibido = 'sube Gran%22de 50%25',
    Dice([Recibido, Copy(J['nodeOutput'].Txt, 1, 200)]));
  if Existe(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('raise_130', 'delphi_desktop: command=raise 1.30', TRaise130);

end.
