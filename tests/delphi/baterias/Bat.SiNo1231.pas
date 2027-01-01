unit Bat.SiNo1231;

{ Un ajuste de si/no se lee con UNA gramatica (V110 de la 1.23.1).

  El ReadBool de la RTL (System.IniFiles: ReadInteger + StrToIntDef) leia 'true'
  y 'false' escritos con letras como el DEFECTO: [CORS] Enabled=false dejaba CORS
  encendido. Las variables de entorno se leian con '= 1' o '<> 0':
  DELPHI_MCP_LIBRARY_ZONE=false dejaba la zona de biblioteca encendida. Ahora UNA
  gramatica (Lsp.Settings.LeeSiNo): 1/0, true/false, yes/no, on/off; lo demas, el
  valor CERRADO y una nota al arrancar (David: "cerrado y nunca callado").

    S1  [CORS] Enabled=false: la respuesta no lleva cabeceras CORS (ROJO contra la
        build anterior: las llevaba)
    S2  (control) [CORS] Enabled=true: las lleva
    S3  [CORS] Enabled=quizas: el lado cerrado y el log de arranque lo dice. El de
        CORS es ENCENDIDO: apagado no valida el Origin (V161 de la 1.23.1; aqui
        decia apagado, y V161 cambio el lector sin esta bateria)
    S4  DELPHI_MCP_LIBRARY_ZONE=false: delphi_workspace sin la zona de biblioteca
        (ROJO: la daba)
    S5  (control) sin la variable, la zona esta (su defecto)

  De tests\python\test_si_no_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'bateria-si-no';

type
  TSiNo1231 = class(TPrueba)
  strict private
    Init: TJson;
    procedure ConCors(out ASale1: string; out ASale2: string; out ASale3: Integer; const Valor: string; N: Integer);
    procedure Zona(out ASale1: Boolean; out ASale2: TJson; const Extra: array of const);
  public
    procedure Mide; override;
  end;

{ Un servidor HTTP con [CORS] Enabled=<valor>: (la cabecera CORS de su respuesta a una peticion con Origin, su log de arranque, el status HTTP). }
procedure TSiNo1231.ConCors(out ASale1: string; out ASale2: string; out ASale3: Integer; const Valor: string; N: Integer);
begin
  var D := Base + '\' + Format('cors-%d', [N]);
  var Exe_ := CopiaExe(D, []);
  EscribeDos(D + '\settings.ini', Format('[CORS]'#10'Enabled=%s'#10#10'[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10,
    [Valor, TOKEN, Jaula]));
  var Puerto := PuertoLibre;
  var Ruta := D + '\salida.log';
  var Proc := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1'], Exe_, False, Ruta);
  // un origen PERMITIDO por los de fabrica (localhost): uno que no lo esta recibe 403 sin cabeceras CORS, y S1 pasaba por
  // ESO contra la build anterior (medido con una sonda)
  var R := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Puerto]), Init.Txt, TOKEN, '', ACEPTA_STREAMABLE, 120,
    ['Origin: http://localhost']);
  Para(Proc);
  ASale1 := R.Cabecera('Access-Control-Allow-Origin');
  ASale2 := DeUtf8(Crudo(Ruta));
  ASale3 := R.Codigo;
end;

{ Si delphi_workspace de un stdio con ese entorno ensena la zona de biblioteca. }
procedure TSiNo1231.Zona(out ASale1: Boolean; out ASale2: TJson; const Extra: array of const);
begin
  Arranca(EntornoDe(Extra), 120, '', CopiaExe(Base + '\' + Format('zona-%d', [Length(Extra)]), []));
  var Ws := TJson.De(Llama('delphi_workspace', []));
  ASale1 := Ws['readableExtra'].Algo;
  ASale2 := Ws;
end;

procedure TSiNo1231.Mide;
begin
  Init := Dic(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params',
    Obj(['protocolVersion', PROTOCOLO, 'capabilities', Obj([]), 'clientInfo', Obj(['name', 'si-no', 'version', '1'])])]);
  var Cab: string;
  var Log: string;
  var St: Integer;
  ConCors(Cab, Log, St, 'false', 1);
  // con la respuesta de VERDAD (200): sin ella, un 403 o una peticion que no llego tampoco traian cabeceras (revisor de
  // baterias de la 1.27)
  Check('S1 [CORS] Enabled=false: sin cabeceras CORS', (St = 200) and (Cab = ''), Dice([St, Cab]));
  ConCors(Cab, Log, St, 'true', 2);
  Check('S2 (control) [CORS] Enabled=true: con ellas', Cab = 'http://localhost', Cab);
  ConCors(Cab, Log, St, 'quizas', 3);
  var Nota := Format(SL_GUARD_SINO_ILEGIBLE_FMT, ['[CORS] Enabled', 'quizas', '1']);
  Check('S3 [CORS] Enabled=quizas: el lado cerrado (CORS encendido, valida el Origin) y el log de arranque lo dice',
    (Cab = 'http://localhost') and Log.Contains(Nota), Dice([Cab, Cola(Log, 600)]));
  var Hay: Boolean;
  var Ws: TJson;
  Zona(Hay, Ws, ['DELPHI_MCP_LIBRARY_ZONE', 'false']);
  // sobre un delphi_workspace que CONTESTO (sus roots): con ws={} tambien "no hay zona" (revisor de baterias de la 1.27)
  Check('S4 DELPHI_MCP_LIBRARY_ZONE=false: delphi_workspace sin la zona de biblioteca', Ws.Trae('roots') and not Hay,
    Copy(Ws.Txt, 1, 300));
  Zona(Hay, Ws, []);
  Check('S5 (control) sin la variable, la zona esta (su defecto)', Hay, Copy(Ws.Txt, 1, 300));
end;

initialization
  Apunta('si_no_1231', 'si/no 1.23.1 (V110)', TSiNo1231);

end.
