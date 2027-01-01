unit Bat.PantallaCambio135;

{ W23 de la 1.35: un gesto de delphi_desktop dice como DATO si la pantalla cambio.

  De 2.936 toques el 3 % eran repetidos, y un drag costo 11 minutos sin saber si habia hecho algo. Los dos nodos
  comparan la captura de antes del gesto con la de despues (Lsp.Png: CambioEntrePixeles, y PixelesDePng en Linux) y lo
  dicen en una linea del protocolo (CHANGED=, Lsp.TextoDelNodo); el servidor la da como screenChanged, changedPixels y
  changedBox (x,y,w,h, lo que lee region=). Aqui lo del SERVIDOR, con el banco de test_desktop_1301: un nodo de mentira
  que dice CAPTURE=, dos ventanas y, segun el gesto, su CHANGED=. Sin PAServer ni escritorio. La comparacion de los
  nodos la miden las pruebas de la casa (LspTests.Images: el lector de pixeles contra el de la VCL) y el vivo.

    C1 tap con CHANGED de 1234 pixeles: screenChanged true, changedPixels 1234, changedBox "10,20,300,40" y la linea no
       llega al agente en nodeOutput (ROJO contra b3855afd: sin screenChanged)
    C2 tap con CHANGED de 0: screenChanged false y ni changedPixels ni changedBox (ROJO: sin screenChanged)
    C3 control: un nodo que no lo dice (uno de antes): ni screenChanged, ni error
    C4 changedBox se le puede dar a region= tal cual: un screenshot con ella recorta a ese rectangulo

  De tests\python\test_pantalla_cambio_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Maquina;

const
  PROFILE = 'cambio135';
  NOMBRE = 'NodoCambio';

type
  TPantallaCambio135 = class(TPrueba)
  strict private
    Dproj: string;
    function Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const; T: Integer = 240): string;
    function Corrio(const R: string): Boolean;
    function Corto(const T: TJson): string;
  public
    procedure Mide; override;
  end;

function TPantallaCambio135.Gesto(const Srv: TCliente; const Cmd: string; const Extra: array of const; T: Integer = 240): string;
begin
  var A := Obj(['command', Cmd, 'profile', PROFILE, 'project', Dproj, 'inline', False, 'out', Base + '\g.png']);
  Anade(A, Extra);
  Result := Srv.Call('delphi_desktop', A, T);
end;

{ Si el nodo de mentira llego a correr: su linea ARGS esta en la respuesta. }
function TPantallaCambio135.Corrio(const R: string): Boolean;
begin
  Result := R.Contains('ARGS:');
end;

function TPantallaCambio135.Corto(const T: TJson): string;
begin
  Result := Copy(string.Join(' ', Palabras(T.Txt)), 1, 400);
end;

procedure TPantallaCambio135.Mide;
begin
  // tambien si algo revienta a medias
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
  Arranca(Env, 400);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', NOMBRE, 'dir', Prjdir], 120);
  Check('preparacion: el proyecto del nodo de mentira', not Fallo(R), Copy(R, 1, 200));
  // tap 5 5: cambio de 1234 pixeles; tap 6 6: nada cambio; tap 7 7: un nodo que no lo dice
  Escribe(Prjdir + '\' + NOMBRE + '.dpr', Crlf(Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  ' +
      'System.SysUtils;'#10#10'var'#10'  I: Integer;'#10'  S: string;'#10#10'begin'#10'  S := '''';'#10'  for I := 2 to ' +
      'ParamCount do'#10'    S := S + '' '' + ParamStr(I);'#10'  Writeln(''[NODE-990] ARGS:'' + Copy(S, 1, 40));'#10'  ' +
      'Writeln(''CAPTURE=/tmp/captura.png'');'#10'  if Pos('' 5 5'', S) = 1 then'#10'    Writeln(''  CHANGED=1234 10 20 ' +
      '300 40'');'#10'  if Pos('' 6 6'', S) = 1 then'#10'    Writeln(''  CHANGED=0 0 0 0 0'');'#10'  Writeln(''  2 ' +
      'visible windows:'');'#10'  Writeln(''  WINDOW 0 0 1280 720 Grande'');'#10'  Writeln(''  WINDOW 1000 330 165 59 ' +
      'Tip'');'#10'end.'#10, [NOMBRE])));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600));
  var Salida := B['output'];
  Check('preparacion: el nodo de mentira compila', B['success'].Si and TFile.Exists(RutaReal(Salida.Txt)),
    Dice([B['success'].Txt, Salida.Txt, B['errors'].Txt]));
  CreaCarpeta(Deploy);
  CopiaFichero(RutaReal(Salida.Txt), Deploy + '\' + NOMBRE + '.exe');
  EscribeCrudo(Captura, UnPng(1280, 720));
  // C1
  R := Gesto(Srv, 'tap', ['x', '5', 'y', '5']);
  var J := TJson.De(R);
  Check('C1 tap con CHANGED de 1234: screenChanged true, changedPixels 1234 y changedBox "10,20,300,40" (ROJO contra ' +
      'b3855afd: sin screenChanged)', Corrio(R) and J['screenChanged'].Si and (J['changedPixels'].Num = 1234) and
    (J['changedBox'].Txt = '10,20,300,40'), Dice([Junta(Ordena(J.Textos)), J['screenChanged'].Txt, J['changedBox'].Txt]));
  Check('C1b la linea CHANGED= no le llega al agente en nodeOutput (va en screenChanged)', not R.Contains('CHANGED='),
    Corto(J['nodeOutput']));
  // C2
  R := Gesto(Srv, 'tap', ['x', '6', 'y', '6']);
  J := TJson.De(R);
  Check('C2 tap con CHANGED de 0: screenChanged false, sin changedPixels ni changedBox (ROJO: sin screenChanged)',
    Corrio(R) and J['screenChanged'].No and not J.Trae('changedPixels') and not J.Trae('changedBox'),
    Dice([Junta(Ordena(J.Textos)), J['screenChanged'].Txt]));
  // C3
  R := Gesto(Srv, 'tap', ['x', '7', 'y', '7']);
  J := TJson.De(R);
  Check('C3 control: un nodo que no lo dice (uno de antes): ni screenChanged ni error, con su captura', Corrio(R) and
    not J.Trae('screenChanged') and not J.Trae('error') and J['frame'].Txt.StartsWith('1280x720@'),
    Dice([Junta(Ordena(J.Textos)), J['error'].Txt]));
  // C4
  R := Gesto(Srv, 'screenshot', ['region', '10,20,300,40']);
  J := TJson.De(R);
  Check('C4 changedBox va tal cual a region=: el screenshot recorta a 300x40', Corrio(R) and not Fallo(R) and
    J['frame'].Txt.StartsWith('300x40@'), Dice([Junta(Ordena(J.Textos)), J['frame'].Txt]));
  if Existe(Recuerdo) then
    Borra(Recuerdo);
end;

initialization
  Apunta('pantalla_cambio_135', 'delphi_desktop 1.35 (W23): screenChanged, lo que un gesto cambio en la pantalla',
    TPantallaCambio135);

end.
