unit Bat.PorDondeVa139;

{ Por donde va una llamada larga, en sus avisos y en el estado de su tarea (M2 de la 1.39).

  Un aviso de progreso decia solo la herramienta y los segundos: "delphi_build is still running (45 s)". Quien espera no
  sabia si su compilacion esperaba detras de otra, si ya eran las pruebas las que corrian o cuanto le quedaba a un lote.
  Ahora la herramienta lo dice en una linea (Lsp.MemoriaDeLaLlamada.VaPor) y sale detras de los segundos.

    V1 delphi_build: que proyecto compila, con su configuracion y su plataforma
    V2 dos a la vez: el segundo dice que espera a otro, y despues que compila el suyo
    V3 delphi_test: primero la compilacion y despues que las pruebas corren, con su corte
    V4 ...y en el estado de su tarea (tasks/get), lo mismo
    V5 delphi_references: por que aparicion va, de cuantas, siempre hacia delante
    V6 delphi_designer insert de uno en uno (una pieza no visual por medio): por que entrada va
    V7 delphi_designer set de uno en uno (la misma propiedad dos veces): por que entrada va
    V8 ninguno de esos avisos lleva una ruta: no pasan por el filtro de salida
    N1 una herramienta que no dice nada: el aviso de siempre, sin coma detras de los segundos

  De tests\python\test_por_donde_va_139.py. }

interface

implementation

uses
  System.Types, System.IOUtils, System.SysUtils, System.JSON, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = 'por donde va una llamada larga (1.39)';
  EXTENSION = 'io.modelcontextprotocol/tasks';
  TOKEN = 'por-donde-va-0123456789abcdef';

type
  { Lo que dijo una llamada: por donde iba en cada aviso (sin repetir seguidos), y su respuesta. }
  TDicho = record
    Dichos: TArray<string>;
    Texto: string;
    Mensaje: TJson;
  end;
  TPorDondeVa139 = class(TPrueba)
  strict private
    Url: string;
    Ultima: Integer;
    Avisos: TArray<string>;
    function Va(const T: string): string;
    procedure Oido(const T: string);
    function Pide(const Metodo: string; Params: TJSONObject; Ofrece: TJSONObject = nil): TArray<string>;
    function Dice_(const AFormato: string; const AValores: TArray<string> = nil): string;
    function Llama_(const Name: string; const Args: array of const): TDicho;
    function Crea(const Kind, Nombre: string): string;
    function Cuentas(const Dichos: TArray<string>; const AFormato: string): TArray<TPoint>;
    function SinVolver(const A: TArray<TPoint>; ADe: Integer): Boolean;
    function EnTexto(const A: TArray<TPoint>): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPorDondeVa139.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ Lo que un aviso dice detras de los segundos; '' = nada. }
function TPorDondeVa139.Va(const T: string): string;
begin
  var M := TRegEx.Match(T, '\([\d.]+ s(?:, (.*?))?\);');
  if not M.Success then
    Exit('(sin forma) ' + T);
  Result := '';
  if M.Groups.Count > 1 then
    Result := M.Groups[1].Value;
end;

procedure TPorDondeVa139.Oido(const T: string);
begin
  TMonitor.Enter(Self);
  Avisos := Avisos + [T];
  TMonitor.Exit(Self);
end;

{ Todo lo que manda el servidor por esa peticion, por orden: los avisos, y al final la respuesta. }
function TPorDondeVa139.Pide(const Metodo: string; Params, Ofrece: TJSONObject): TArray<string>;
begin
  var Rid := AtomicIncrement(Ultima);
  var P := ParamsModernos(Params, 'por-donde', PROTOCOLO_MODERNO, False);
  var Meta := P.GetValue<TJSONObject>('_meta');
  if Ofrece = nil then
    Ofrece := TJSONObject.Create;
  Meta.AddPair('io.modelcontextprotocol/clientCapabilities', Ofrece);
  if Metodo = 'tools/call' then
    Meta.AddPair('progressToken', Format('tok-%d', [Rid]));
  var Destino := P.GetValue<string>('name', P.GetValue<string>('taskId', ''));
  Result := MensajesDe(PostSuelto(Url, EnJson(Obj(['jsonrpc', '2.0', 'id', Rid, 'method', Metodo, 'params', P])), TOKEN, '',
    ACEPTA_STREAMABLE, 300, ['MCP-Protocol-Version: ' + PROTOCOLO_MODERNO, 'Mcp-Method: ' + Metodo, 'Mcp-Name: ' + Destino]).Cuerpo);
end;

function TPorDondeVa139.Llama_(const Name: string; const Args: array of const): TDicho;
begin
  Result.Dichos := nil;
  Result.Texto := RespuestaFingida;
  Result.Mensaje := TJson.De('');
  var Ms := Pide('tools/call', Obj(['name', Name, 'arguments', Obj(Args)]));
  for var M in Ms do
    if TJson.De(M)['method'].Txt = 'notifications/progress' then
    begin
      Oido(TJson.De(M)['params']['message'].Txt);
      var D := Va(TJson.De(M)['params']['message'].Txt);
      if (Result.Dichos = nil) or (Result.Dichos[High(Result.Dichos)] <> D) then
        Result.Dichos := Result.Dichos + [D];
    end;
  if Ms = nil then
    Exit;
  Result.Mensaje := TJson.De(Ms[High(Ms)]);
  if Result.Texto = '' then
    Result.Texto := TextoDe(Result.Mensaje);
end;

{ El texto exacto de un SF_VA_* con esos valores. }
function TPorDondeVa139.Dice_(const AFormato: string; const AValores: TArray<string>): string;
begin
  Result := TrozoDeFormato(AFormato, 0, AValores);
end;

function TPorDondeVa139.Crea(const Kind, Nombre: string): string;
begin
  var R := Llama_('delphi_create', ['kind', Kind, 'name', Nombre, 'dir', Jaula + '\' + Nombre]).Texto;
  Result := Jaula + '\' + Nombre + '\' + Nombre + '.dproj';
  Exige(TFile.Exists(Result), Copy(R, 1, 300));
end;

{ Los (por cual, de cuantas) de los avisos de ese texto. }
function TPorDondeVa139.Cuentas(const Dichos: TArray<string>; const AFormato: string): TArray<TPoint>;
begin
  Result := nil;
  for var D in Dichos do
  begin
    var M := TRegEx.Match(D, '^' + PatronDeFormato(AFormato, '(\d+)') + '$');
    if M.Success then
      Result := Result + [Point(StrToInt(M.Groups[1].Value), StrToInt(M.Groups[2].Value))];
  end;
end;

{ Siempre hacia delante, todas de ADe, y llega al menos a la segunda. }
function TPorDondeVa139.SinVolver(const A: TArray<TPoint>; ADe: Integer): Boolean;
begin
  Result := (A <> nil) and (A[High(A)].X >= 2);
  for var I := 0 to High(A) do
    if (A[I].Y <> ADe) or ((I > 0) and (A[I].X < A[I - 1].X)) then
      Exit(False);
end;

function TPorDondeVa139.EnTexto(const A: TArray<TPoint>): string;
begin
  Result := '';
  for var P in Copy(A, 0, 6) do
    Result := Result + Format('%d/%d ', [P.X, P.Y]);
end;

procedure TPorDondeVa139.Mide;
var
  Sale: array [0 .. 1] of TDicho;
  Van: TArray<TPoint>;
begin
  Ultima := 300;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', Format('[Workspace.V]'#10'Token=%s'#10'Roots=%s'#10'AllowTests=1'#10, [TOKEN, Jaula]));
  var Puerto := PuertoLibre;
  ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1', 'DELPHI_MCP_PROGRESS_SECONDS=0.1', 'DELPHI_MCP_TASK_SECONDS=1']);
  Url := Format('http://127.0.0.1:%d/mcp', [Puerto]);
  // V1, V2: un build, y dos a la vez
  var LosDos: TArray<string> := [Crea('project-console', 'Uno'), Crea('project-console', 'Dos')];
  var C := Llama_('delphi_build', ['project', LosDos[0], 'platform', 'Win64', 'config', 'Debug']);
  Check('V1 delphi_build dice que compila (ROJO con la 1.38: solo los segundos)', MatchStr(Dice_(SF_VA_COMPILA_FMT, ['Uno.dproj', 'Debug',
    'Win64']), C.Dichos) and TJson.De(C.Texto)['success'].Si, Dice([Junta(C.Dichos), Copy(C.Texto, 1, 300)]));
  var Hs := EnHilos(2, procedure(N: Integer)
    begin
      Sale[N] := Llama_('delphi_build', ['project', LosDos[N], 'platform', 'Win64', 'config', 'Release']);
    end);
  for var H in Hs do
    H.Start;
  for var H in Hs do
    H.Espera;
  var Esperaron := 0;
  var Bien := True;
  for var N := 0 to 1 do
  begin
    Bien := Bien and TJson.De(Sale[N].Texto)['success'].Si;
    var Desde := IndexStr(Dice_(SF_VA_EN_COLA), Sale[N].Dichos);
    if Desde < 0 then
      Continue;
    Inc(Esperaron);
    Bien := Bien and MatchStr(Dice_(SF_VA_COMPILA_FMT, [ExtractFileName(LosDos[N]), 'Release', 'Win64']), Copy(Sale[N].Dichos, Desde, MaxInt));
  end;
  Check('V2 dos a la vez: uno dice que espera a otro, y luego que compila el suyo', (Esperaron = 1) and Bien, Dice([Junta(Sale[0].Dichos),
    Copy(Sale[0].Texto, 1, 150), Junta(Sale[1].Dichos), Copy(Sale[1].Texto, 1, 150)]));
  // V3, V4: las pruebas, con un test de 4 s
  var Pruebas := Crea('project-test', 'Pruebas');
  var Unidad := Ficheros(ExtractFileDir(Pruebas), '*.pas')[0];
  var Lento := TRegEx.Create('(?is)(implementation.*?\bbegin\b)').Replace(TextoUtf8(Unidad), '$1'#13#10'  Sleep(4000);', 1);
  if not TRegEx.IsMatch(Lento, '(?i)System\.SysUtils') then
    Lento := TRegEx.Create('(?i)(implementation\s)').Replace(Lento, '$1'#13#10'uses'#13#10'  System.SysUtils;'#13#10, 1);
  EscribeCrudo(Unidad, AUtf8(Crlf(Lento.Replace(#13#10, #10))));
  var Corre_ := Dice_(SF_VA_CORRE_TESTS_FMT, ['60']);
  C := Llama_('delphi_test', ['command', 'run', 'project', Pruebas, 'platform', 'Win64', 'config', 'Debug', 'timeoutms', 60000]);
  var Compila_ := IndexStr(Dice_(SF_VA_COMPILA_FMT, ['Pruebas.dproj', 'Debug', 'Win64']), C.Dichos);
  Check('V3 delphi_test: primero compila y despues dice que las pruebas corren, con su corte', C.Texto.Contains('"result":"pass"') and
    (Compila_ >= 0) and MatchStr(Corre_, Copy(C.Dichos, Compila_, MaxInt)), Dice([Junta(C.Dichos), Copy(C.Texto, 1, 400)]));
  var Ms := Pide('tools/call', Obj(['name', 'delphi_test', 'arguments', Obj(['command', 'run', 'project', Pruebas, 'platform', 'Win64', 'config',
    'Debug', 'timeoutms', 60000, 'nobuild', True])]), Obj(['extensions', Obj([EXTENSION, TJSONObject.Create])]));
  var Tid := '';
  if Ms <> nil then
    Tid := TJson.De(Ms[High(Ms)])['result']['taskId'].Txt;
  var Estados: TArray<string> := nil;
  var G := TJson.De('');
  var Fin := Segundos + 60;
  while (Tid <> '') and (Segundos < Fin) do
  begin
    var Suyos := Pide('tasks/get', Obj(['taskId', Tid]), Obj(['extensions', Obj([EXTENSION, TJSONObject.Create])]));
    G := TJson.De(Suyos[High(Suyos)])['result'];
    if G['status'].Txt <> 'working' then
      Break;
    Estados := Estados + [Va(G['statusMessage'].Txt)];
    Oido(G['statusMessage'].Txt);
    Sleep(300);
  end;
  Check('V4 ...y el estado de su tarea dice lo mismo', (Tid <> '') and MatchStr(Corre_, Estados) and (G['status'].Txt = 'completed'),
    Dice([Copy(Junta(Ms), 1, 300), Junta(Copy(Estados, 0, 5)), Copy(G.Txt, 1, 200)]));
  // V5: las apariciones de un nombre, una a una por el motor
  var Usos := '';
  for var K := 0 to 5 do
  begin
    Usos := Usos + Format('procedure P%d;'#13#10'begin'#13#10, [K]);
    for var N := 1 to 40 do
      Usos := Usos + '  Marca(1);'#13#10;
    Usos := Usos + 'end;'#13#10#13#10;
  end;
  Llama_('delphi_create', ['kind', 'unit', 'name', 'UMarca', 'project', LosDos[0], 'content', 'unit UMarca;'#13#10#13#10'interface'#13#10#13#10 +
    'procedure Marca(A: Integer);'#13#10#13#10'implementation'#13#10#13#10'procedure Marca(A: Integer);'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'end.'#13#10]);
  Llama_('delphi_create', ['kind', 'unit', 'name', 'UUsa', 'project', LosDos[0], 'content', 'unit UUsa;'#13#10#13#10'interface'#13#10#13#10 +
    'implementation'#13#10#13#10'uses'#13#10'  UMarca;'#13#10#13#10 + Usos + 'end.'#13#10]);
  C := Llama_('delphi_references', ['path', ExtractFileDir(LosDos[0]) + '\UMarca.pas', 'line', 4, 'character', 10]);
  Van := Cuentas(C.Dichos, SF_VA_USO_FMT);
  var Adelante := Length(Van) >= 2;
  for var I := 1 to High(Van) do
    Adelante := Adelante and (Van[I].X > Van[I - 1].X) and (Van[I].Y = Van[I - 1].Y);
  Check('V5 delphi_references: por que aparicion va, de cuantas, siempre hacia delante', Adelante and (Van[0].Y >= 240),
    Dice([EnTexto(Van), Junta(Copy(C.Dichos, 0, 4)), Copy(C.Texto, 1, 300)]));
  // V6, V7: los lotes del disenador que van de uno en uno
  var Form := Ficheros(ExtractFileDir(Crea('project-vcl', 'Ventana')), '*.dfm')[0];
  for var Fw in ['vcl', 'fmx'] do
    for var N := 1 to 240 do
      if Llama_('delphi_designer', ['command', 'info', 'classname', IfThen(Fw = 'fmx', 'TLabel', 'TButton'), 'framework', Fw]).Texto
        .Contains('"class"') then
        Break
      else
        Sleep(1000);
  C := Llama_('delphi_designer', ['command', 'insert', 'path', Form, 'items', Lista([Obj(['classname', 'TButton', 'component', 'B1']),
    Obj(['classname', 'TTimer', 'component', 'T1']), Obj(['classname', 'TButton', 'component', 'B2'])])]);
  Van := Cuentas(C.Dichos, SF_VA_ENTRADA_FMT);
  Check('V6 insert de uno en uno: por que entrada va, de 3', C.Texto.Contains('"inserted"') and SinVolver(Van, 3), Dice([EnTexto(Van),
    Junta(C.Dichos), Copy(C.Texto, 1, 300)]));
  C := Llama_('delphi_designer', ['command', 'set', 'path', Form, 'items', Lista([Obj(['component', 'B1', 'prop', 'Caption', 'value', 'Uno']),
    Obj(['component', 'B1', 'prop', 'Caption', 'value', 'Dos']), Obj(['component', 'B1', 'prop', 'Caption', 'value', 'Tres'])])]);
  Van := Cuentas(C.Dichos, SF_VA_ENTRADA_FMT);
  Check('V7 set de uno en uno: por que entrada va, de 3', not Fallo(C.Texto) and SinVolver(Van, 3) and
    Crudo(Form).Contains('Caption = ''Tres'''), Dice([EnTexto(Van), Junta(C.Dichos), Copy(C.Texto, 1, 300)]));
  var ConRuta := LosQue(Avisos, function(const A: string): Boolean
    begin
      Result := A.Contains('\') or A.Contains(':/');
    end);
  Check('V8 ningun aviso lleva una ruta', (Length(Avisos) > 20) and (ConRuta = nil), Junta(Copy(ConRuta, 0, 3)));
  // N1: quien no dice nada. La creacion de un proyecto acaba antes; una lista de instalaciones, no siempre: se toma de todo lo oido,
  // que lleva llamadas de las dos clases
  var Mudos := LosQue(Avisos, function(const A: string): Boolean
    begin
      Result := Va(A) = '';
    end);
  Check('N1 sin nada que decir, el aviso de siempre', Todos(Avisos, function(const A: string): Boolean
    begin
      Result := Es(A, SN_SYS_SIGUE_EN_MARCHA_FMT);
    end) and (Mudos <> nil) and Todos(Mudos, function(const A: string): Boolean
    begin
      Result := TRegEx.IsMatch(A, '\([\d.]+ s\);');
    end), Junta(Copy(Mudos, 0, 3)));
end;

initialization
  Apunta('por_donde_va_139', 'por donde va una llamada larga (1.39)', TPorDondeVa139);

end.
