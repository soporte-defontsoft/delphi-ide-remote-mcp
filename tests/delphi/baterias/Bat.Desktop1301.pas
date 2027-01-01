unit Bat.Desktop1301;

{ 1.30.1: delphi_desktop - lo que el servidor hace con la salida del nodo (F3) y el plazo y el tope de type (F4).

  El banco de test_raise_130: el paclient falso corre el lanzador real sobre un "nodo" de mentira que repite sus
  argumentos, dice CAPTURE= y lista dos ventanas. Sin PAServer ni escritorio: lo del SERVIDOR.

    F3 un gesto cuyo nodo dice CAPTURE= y DESPUES "Could not capture:" (lo que escribe ahora el nodo de Linux cuando
       falla la captura de despues del gesto): sin captura, y el motivo en screenshotError; el gesto si se hizo (sin
       "error"). El nodo callaba y el servidor tomaba el ultimo CAPTURE=, el de ANTES del gesto, con ok
    F3b control: el mismo gesto sin esa linea trae su captura
    F4 type a un destino LINUX de un texto de mas caracteres de los que caben (el tope sale del de remote-run, del
       plazo del nodo y de lo que tarda una pulsacion del nodo de Linux: NodeProtocolo.inc): DESK-038, y el nodo NO
       corre. F4c control: con el tope justo, no es DESK-038. El tope se juzga antes de ejecutar nada, asi que basta
       un perfil Linux64 sin nodo
    F4w el mismo texto a un destino WINDOWS corre: su nodo manda el texto entero de una vez (SendInput), sin pausa
       por tecla, y ni el tope ni el plazo largo son suyos. El tope se le aplicaba tambien (revisores de la 1.30.1)
    F5 (ronda 7) type con una sola coordenada: DESK-013, y el nodo no corre (antes la ignoraba y tecleaba en el foco)
    Lo que NO mide: que el plazo de Linux crezca con el texto (PlazoDeType). El nodo de mentira es de Windows y el
       paclient falso no corre uno de Linux: se mide en vivo contra un escritorio Linux (2-dic, plan-1-30-1)

  De tests\python\test_desktop_1301.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

const
  PROFILE = 'desk1301';
  PROFILE_LINUX = 'desk1301l';
  NOMBRE = 'NodoParche';

type
  TDesktop1301 = class(TPrueba)
  strict private
    Dproj: string;
    function Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const; T: Integer = 240): string;
    function Corrio(const R: string): Boolean;
    function Corto(const T: string): string;
  public
    procedure Mide; override;
  end;

function TDesktop1301.Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const; T: Integer = 240): string;
begin
  var A := Obj(['command', Cmd, 'profile', PROFILE, 'project', Dproj, 'inline', False, 'out', Base + '\g.png']);
  Anade(A, Extra);
  Result := Srv.Call('delphi_desktop', A, T);
end;

{ Si el nodo de mentira llego a correr: su linea ARGS esta en la respuesta. }
function TDesktop1301.Corrio(const R: string): Boolean;
begin
  Result := R.Contains('ARGS:');
end;

function TDesktop1301.Corto(const T: string): string;
begin
  Result := Copy(string.Join(' ', Palabras(T)), 1, 300);
end;

procedure TDesktop1301.Mide;
begin
  // tambien si algo revienta a medias
  var Serverdir := ExtractFileDir(Exe);
  var RunjobEXE := NodoJunto(Serverdir);
  var Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // SOLO de esta bateria: el tamano recordado (D17) va por workspace y perfil
  // el destino Linux64 de F4: el tope se juzga antes de ejecutar
  var Prjdir := Base + '\proj';
  Dproj := Prjdir + '\' + NOMBRE + '.dproj';
  var Deploy := Scratch + '\' + NOMBRE;
  var Captura := Deploy + '\captura.png';
  var Recuerdo := EscritorioVisto(PROFILE);
  if Existe(Recuerdo) then
    Borra(Recuerdo);
  // el tope de type, de las constantes de las que sale (nunca copiado)
  var MSTecla := EnteroDelFuente('DesktopNode/NodeProtocolo.inc', 'NODO_MS_POR_TECLA');
  var Plazo := EnteroDelFuente('Server/Mcp.Tools.Desktop.pas', 'PLAZO_DEL_NODO_MS');
  var TopeRR := StrToInt(CadenaDelFuente('Server/Lsp.Texts.pas', 'TOPE_REMOTE_RUN'));
  var TopeType := (TopeRR - Plazo) div (2 * MSTecla);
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
  AppdataPerfil(Base, PROFILE_LINUX, '127.0.0.1', 'Linux64');
  Env := Env + ['APPDATA=' + Ad];
  Env := Env + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  Arranca(Env, 400);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
  Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
  // el tap en 5,5 hace lo que el nodo de Linux cuando falla la captura de DESPUES del gesto: ya dijo la de antes y ahora dice
  // que no pudo
  Escribe(Prjdir + '\' + NOMBRE + '.dpr', Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  ' +
      'System.SysUtils;'#10#10'var'#10'  I: Integer;'#10'  S: string;'#10#10'begin'#10'  S := '''';'#10'  for I := 2 to ' +
      'ParamCount do'#10'    S := S + '' '' + ParamStr(I);'#10'  Writeln(''[NODE-990] ARGS:'' + Copy(S, 1, 40));'#10'  ' +
      'Writeln(''CAPTURE=/tmp/captura.png'');'#10'  Writeln(''  2 visible windows:'');'#10'  Writeln(''  WINDOW 0 0 ' +
      '1280 720 Grande'');'#10'  Writeln(''  WINDOW 1000 330 165 59 Tip'');'#10'  if Pos('' 5 5'', S) = 1 then'#10'    ' +
      'Writeln(''  Could not capture: el portal dijo que no (sonda F3)'');'#10'end.'#10, [NOMBRE])));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
  var Salida := B['output'];
  Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
    Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
  CreaCarpeta(Deploy);
  CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
  EscribeCrudo(Captura, UnPng(1280, 720));
  // F3
  R := Gesto(Srv, 'tap', ['x', '5', 'y', '5']);
  var J := TJson.De(R);
  Check('F3 CAPTURE= y despues "Could not capture:": sin captura, el motivo en screenshotError, y el gesto hecho',
    Corrio(R) and not J.Trae('frame') and J['screenshotError'].Trae('sonda F3') and not J.Trae('error'),
    Dice([Junta(Ordena(J.Textos)), J['screenshotError'].Txt, J['error'].Txt]));
  R := Gesto(Srv, 'tap', ['x', '6', 'y', '6']);
  J := TJson.De(R);
  Check('F3b control: el mismo gesto sin esa linea trae su captura y no screenshotError', Corrio(R) and
    J['frame'].Txt.StartsWith('1280x720@') and not J.Trae('screenshotError') and not J.Trae('error'),
    Dice([Junta(Ordena(J.Textos)), J['screenshotError'].Txt]));
  // F4
  R := Gesto(Srv, 'type', ['profile', PROFILE_LINUX, 'text', StringOfChar('a', TopeType + 1)]);
  Check(Format('F4 type a Linux de %d caracteres (tope %d): DESK-038, y el nodo no corre', [TopeType + 1, TopeType]),
    Abre(R, SR_DESKTOP_TYPE_LARGO_FMT) and not Corrio(R), Corto(R));
  R := Gesto(Srv, 'type', ['profile', PROFILE_LINUX, 'text', StringOfChar('b', TopeType)]);
  Check(Format('F4c control: a Linux con el tope justo (%d), el nodo corre', [TopeType]), Corrio(R) and not Fallo(R), Corto(R));
  R := Gesto(Srv, 'type', ['text', StringOfChar('a', TopeType + 1), 'x', '7', 'y', '7']);
  Check(Format('F4w el mismo texto (%d caracteres) a Windows: el nodo corre, sin tope', [TopeType + 1]), Corrio(R) and
    not Fallo(R) and not Abre(R, SR_DESKTOP_TYPE_LARGO_FMT), Corto(R));
  // F5 (ronda 7, revisor del paisaje C): type con UNA sola coordenada no la ignora en silencio (tecleaba donde estuviera el
  // foco): DESK-013, y el nodo no corre, como en delphi_adb type
  R := Gesto(Srv, 'type', ['text', 'hola', 'x', '7']);
  Check('F5 type con x y sin y: DESK-013 y el nodo no corre (ROJO: tecleaba donde estuviera el foco)',
    Abre(R, SR_DESKTOP_NEEDXY_FMT) and not Corrio(R), Corto(R));
  if Existe(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('desktop_1301', 'delphi_desktop 1.30.1: la captura que falla tras el gesto, y el plazo y el tope de type',
    TDesktop1301);

end.
