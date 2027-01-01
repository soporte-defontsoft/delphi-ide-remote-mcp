unit Bat.PlazoConLatidos138;

{ 1.38: lo que espera un cliente lo dice SU llamada, y lo que esta en marcha lo dice a las demas.

  Una edicion del disenador se rendia a los 50 s con cualquier cliente, por los antiguos que se van al minuto; los de ahora
  piden el progreso (_meta.progressToken), reciben un latido cada 15 s y aguantan cuatro minutos o mas. El 26-dic-2026,
  cinco ediciones rendidas en una manana con un cliente que aguanta 300 s (David: "que demos compatibilidad con los
  antiguos no quiere decir que perdamos funcionalidades de los modernos"). Lsp.MemoriaDeLaLlamada.EsperaDelCliente lo decide por
  llamada. Y con llamadas de minutos, y un cliente que las pasa a segundo plano, otra edicion - del mismo agente - puede
  llegar a mitad: el disenador y el rename se apuntan en Lsp.EnCurso, como un build.

    P1 SIN progressToken, una tanda que tarda mas de 50 s: DSGN-254 antes del minuto y nada escrito (lo de siempre)
    P2 la MISMA tanda CON progressToken: se escribe entera, pasados los 50 s (ROJO sin el arreglo)
    P3 CON progressToken y el form colgado al cargar: DSGN-185 al agotarse UNA carga (el minuto de un preview), no a los
       cuatro minutos, y nada escrito
    P4 mientras P2 sigue, otra llamada: editar la unidad de ese form, SYS-043; un set del form, SYS-043; leerlo contesta y
       lleva SYS-044; y al acabar, la edicion pasa (ROJO sin el arreglo: se escribia, y P2 tiraba lo juzgado)
    P5 mientras un rename apply sigue, una edicion de su fichero: SYS-043 (ROJO sin el arreglo)
    P6 (1.41) tres ediciones del disenador detras de un build de otro proyecto que tarda mas de 50 s: la que espera sin
       latidos dice que fue la cola (DSGN-290), tambien en una tanda, y no que el form tarda en juzgarse ni que se parta la
       lista (informe de campo del 1-ene-2027: 273 s detras de un Deploy; ROJO en la 1.40.0: DSGN-185 y DSGN-254); la que
       late se escribe al acabar el build; y repetida, entra

  La lentitud, medida y no esperada: los ayudantes que pintan corren unas centesimas de cada dos segundos (mc.suspende).

  De tests\python\test_plazo_con_latidos_138.py. }

interface

implementation

uses
  System.StrUtils, System.SysUtils, System.JSON, Bat.Maquina, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'plazo-con-latidos-138-0123456789';

type
  { Un servidor por HTTP con un proyecto VCL y sus ayudantes, y sus llamadas del protocolo moderno. }
  TServidorDe138 = class
  strict private
    FRid: Integer;
    FUrl: string;
  public
    Proc: TServidorHttp;
    Nombre, Dfm, Pas: string;
    constructor Create(AProc: TServidorHttp; APuerto: Integer; const ANombre: string);
    function Llama(const ATool: string; const AArgs: array of const; ALatido: Boolean = False; const AAgente: string = 'agente-a'): string;
    procedure Prepara(const AJaula: string);
    { La tanda: lo que contesta, y lo que tarda. }
    function Inserta(ALatido: Boolean; out ATardo: Double): string;
    function Tanda(ACuantos: Integer): TJSONArray;
    { Sus ayudantes, los que haya en cada momento, AParado ms parados de cada AParado + 25, hasta que AAcaba. }
    procedure Frena(AParado: Integer; AAcaba: TFunc<Boolean>);
    function LosDos: string; // el form y su unidad, como estan en el disco
    procedure Suelta;
  end;
  TPlazoConLatidos138 = class(TPrueba)
  strict private
    SinLatido, UnaCarga, ConLatido: Double;
    procedure P1(S: TServidorDe138);
    procedure P2(S: TServidorDe138);
    procedure P3(S: TServidorDe138);
    procedure P5(S: TServidorDe138);
    procedure P6(S: TServidorDe138);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

const
  PARADO = 2000; // de cada vuelta de Frena, en ms
  CUANTOS = 20;

var
  Cerrojo: TObject; // los Check de los cuatro hilos, de uno en uno

procedure Comprueba(const ANombre: string; AOk: Boolean; const ADetalle: string);
begin
  TMonitor.Enter(Cerrojo);
  try
    Check(ANombre, AOk, ADetalle);
  finally
    TMonitor.Exit(Cerrojo);
  end;
end;

constructor TServidorDe138.Create(AProc: TServidorHttp; APuerto: Integer; const ANombre: string);
begin
  inherited Create;
  Proc := AProc;
  Nombre := ANombre;
  FUrl := Format('http://127.0.0.1:%d/mcp', [APuerto]);
end;

function TServidorDe138.Llama(const ATool: string; const AArgs: array of const; ALatido: Boolean; const AAgente: string): string;
begin
  var Rid := Format('%s-%d', [AAgente, AtomicIncrement(FRid)]);
  var P := ParamsModernos(Obj(['name', ATool, 'arguments', Obj(AArgs)]), AAgente);
  if ALatido then
    P.GetValue<TJSONObject>('_meta').AddPair('progressToken', Rid);
  Result := RespuestaFingida;
  if Result <> '' then
    Exit;
  Result := SIN_RESPUESTA;
  for var M in MensajesDe(PostSuelto(FUrl, EnJson(Obj(['jsonrpc', '2.0', 'id', Rid, 'method', 'tools/call', 'params', P])), TOKEN, '',
    ACEPTA_STREAMABLE, 300, ['MCP-Protocol-Version: ' + PROTOCOLO_MODERNO, 'Mcp-Method: tools/call', 'Mcp-Name: ' + ATool]).Cuerpo) do
    if TJson.De(M)['id'].Txt = Rid then
      Result := TextoDe(TJson.De(M));
end;

procedure TServidorDe138.Prepara(const AJaula: string);
begin
  for var Fw in ['vcl', 'fmx'] do
  begin
    var R := '';
    for var N := 1 to 240 do
    begin
      R := Llama('delphi_designer', ['command', 'info', 'classname', IfThen(Fw = 'fmx', 'TLabel', 'TButton'), 'framework', Fw]);
      if TablaLista(R) then
        Break;
      Sleep(1000);
    end;
    Comprueba(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  var D := AJaula + '\App';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', D]);
  Dfm := D + '\UMain.dfm';
  Pas := D + '\UMain.pas';
  // una tanda pequena antes: la caja de paquetes hecha y el juez vivo
  var R := Llama('delphi_designer', ['command', 'insert', 'path', Dfm, 'classname', 'TLabel', 'component', 'Viejo']);
  Comprueba(Format('fixture: el proyecto y un primer control (%s)', [Nombre]), not Fallo(R), Copy(R, 1, 200));
end;

function TServidorDe138.Tanda(ACuantos: Integer): TJSONArray;
begin
  // las no visuales van de una en una (los controles, desde la 1.39, juntos aunque haya una por medio): muchas cargas, y ninguna
  // larga
  Result := TJSONArray.Create;
  for var I := 1 to ACuantos do
    Result.AddElement(Obj(['classname', 'TTimer', 'component', Format('Reloj%d', [I]), 'props', Format('Interval=%d', [100 * I])]));
end;

function TServidorDe138.Inserta(ALatido: Boolean; out ATardo: Double): string;
begin
  var T0 := Segundos;
  Result := Llama('delphi_designer', ['command', 'insert', 'path', Dfm, 'items', Tanda(CUANTOS)], ALatido);
  ATardo := Segundos - T0;
end;

procedure TServidorDe138.Frena(AParado: Integer; AAcaba: TFunc<Boolean>);
begin
  while not AAcaba() do
  begin
    var Suyos: TArray<Integer> := nil;
    for var Cual in RENDERIZADORES do
      for var P in HijosDe(Proc.Pid, Cual) do
        if Suspende(P) then
          Suyos := Suyos + [P];
    var Hasta := Segundos + AParado / 1000;
    while (Segundos < Hasta) and not AAcaba() do
      Sleep(10);
    for var P in Suyos do
      Reanuda(P);
    Sleep(25);
  end;
end;

function TServidorDe138.LosDos: string;
begin
  Result := Crudo(Dfm) + '|' + Crudo(Pas);
end;

procedure TServidorDe138.Suelta;
begin
  for var Cual in RENDERIZADORES do
    for var P in HijosDe(Proc.Pid, Cual) do
      Reanuda(P);
end;

function TPlazoConLatidos138.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TPlazoConLatidos138.P1(S: TServidorDe138);
var
  Acaba: Boolean;
  Dt: Double;
  R: string;
begin
  Acaba := False;
  var Antes := S.LosDos;
  var Freno := EnHilo(procedure
    begin
      S.Frena(PARADO, function: Boolean
        begin
          Result := Acaba;
        end);
    end);
  Freno.Start;
  try
    R := S.Inserta(False, Dt);
  finally
    Acaba := True;
    Freno.Espera(30);
  end;
  Comprueba(Format('P1 sin progressToken: DSGN-254 entre %.0f s y el minuto y medio, y nada escrito', [SinLatido]),
    Es(R, SR_DESIGNER_LOTE_SIN_TIEMPO_FMT) and (SinLatido <= Dt) and (Dt < 90) and (S.LosDos = Antes), Dice([Format('%.1f s', [Dt]),
    Copy(R, 1, 300)]));
end;

procedure TPlazoConLatidos138.P2(S: TServidorDe138);
var
  Acaba: Boolean;
  Dt: Double;
  R: string;
begin
  Acaba := False;
  R := '';
  Dt := 0;
  var Freno := EnHilo(procedure
    begin
      S.Frena(PARADO, function: Boolean
        begin
          Result := Acaba;
        end);
    end);
  Freno.Start;
  var Hilo := EnHilo(procedure
    begin
      R := S.Inserta(True, Dt);
    end);
  try
    Hilo.Start;
    Sleep(5000);
    var Suya := ExtractFileDir(S.Dfm);
    var Antes := S.LosDos;
    var Re := S.Llama('delphi_edit', ['path', S.Pas, 'adduses', 'System.DateUtils'], False, 'agente-b');
    var Rs := S.Llama('delphi_designer', ['command', 'set', 'path', S.Dfm, 'component', 'Viejo', 'prop', 'Caption', 'value', 'otro'], False,
      'agente-b');
    var Rl := S.Llama('delphi_read', ['path', S.Dfm, 'toline', 3], False, 'agente-b');
    var Rc := S.Llama('delphi_create', ['kind', 'unit', 'name', 'UDeOtro', 'dir', Suya], False, 'agente-b');
    Comprueba('fixture: la tanda seguia en marcha', Hilo.Vivo, Copy(R, 1, 300));
    Comprueba('P4 una unidad nueva en la carpeta de ese form, si (revisor de la 1.38; ROJO en 7c8eadcc: SYS-043)', not Fallo(Rc) and
      TFile.Exists(Suya + '\UDeOtro.pas'), Copy(Rc, 1, 300));
    for var Tool in ['delphi_delete', 'delphi_move'] do
    begin
      var Rb := (if Tool = 'delphi_delete' then S.Llama(Tool, ['path', Suya], False, 'agente-b') else S.Llama(Tool, ['path', Suya, 'dest',
        Suya + 'Otra'], False, 'agente-b'));
      Comprueba(Format('P4 %s de la carpeta entera: SYS-043, y sigue ahi (revisor de la 1.38; ROJO en b6ae1e23: la edicion acababa en ' +
        'SYS-006 INTERNAL)', [Tool]), Es(Rb, SR_SYS_OPERACION_EN_CURSO_FMT) and TFile.Exists(S.Dfm), Copy(Rb, 1, 300));
    end;
    Comprueba('P4 editar la unidad de un form que se esta editando: SYS-043 y nada cambia', Es(Re, SR_SYS_OPERACION_EN_CURSO_FMT) and
      (S.LosDos = Antes), Copy(Re, 1, 300));
    Comprueba('P4 ...un set de ese form: SYS-043', Es(Rs, SR_SYS_OPERACION_EN_CURSO_FMT), Copy(Rs, 1, 300));
    Comprueba('P4 ...leerlo contesta y lleva SYS-044', Es(Rl, SN_SYS_OPERACION_EN_CURSO_FMT) and Rl.Contains('object'), Cola(Rl, 400));
    Hilo.Espera(300);
  finally
    Acaba := True;
    Freno.Espera(30);
  end;
  Comprueba(Format('P2 con progressToken la misma tanda se escribe entera, pasados los %.0f s (ROJO sin el arreglo)', [SinLatido]),
    Iguales(TJson.De(R)['inserted'].Textos, CadaNumero(1, CUANTOS, function(I: Integer): string
    begin
      Result := Format('Reloj%d', [I]);
    end)) and (SinLatido < Dt) and (Dt < ConLatido) and Crudo(S.Dfm).Contains('object Reloj20: TTimer'), Dice([Format('%.1f s', [Dt]),
    Copy(R, 1, 300)]));
  R := S.Llama('delphi_edit', ['path', S.Pas, 'adduses', 'System.DateUtils'], False, 'agente-b');
  Comprueba('P4 ...y al acabar, la edicion pasa', not Fallo(R) and Crudo(S.Pas).Contains('System.DateUtils'), Copy(R, 1, 300));
end;

procedure TPlazoConLatidos138.P3(S: TServidorDe138);
var
  Acaba: Boolean;
  Dt: Double;
  R: string;
begin
  Acaba := False;
  var Antes := S.LosDos;
  var Freno := EnHilo(procedure
    begin
      S.Frena(600000, function: Boolean
        begin
          Result := Acaba;
        end);
    end);
  Freno.Start;
  Sleep(500);
  try
    var T0 := Segundos;
    R := S.Llama('delphi_designer', ['command', 'insert', 'path', S.Dfm, 'classname', 'TButton', 'component', 'B'], True);
    Dt := Segundos - T0;
  finally
    Acaba := True;
    Freno.Espera(30);
  end;
  Comprueba(Format('P3 con progressToken y el form colgado al cargar: DSGN-185 tras una carga (menos de %.0f s, no %.0f), nada escrito',
    [UnaCarga + 15, ConLatido]), Es(R, SR_DESIGNER_JUEZ_TARDO_FMT) and (Dt < UnaCarga + 15) and (S.LosDos = Antes),
    Dice([Format('%.1f s', [Dt]), Copy(R, 1, 300)]));
end;

procedure TPlazoConLatidos138.P5(S: TServidorDe138);
var
  Suya: string;
begin
  var R := S.Llama('delphi_edit', ['path', S.Pas, 'insert', 'rutina-global', 'visible', True, 'code',
    'function Cuenta: Integer;'#10'begin'#10'  Result := 1;'#10'end;']);
  Check('fixture: una funcion que renombrar', not Fallo(R), Copy(R, 1, 200));
  var Linea := IndiceDe(Lineas(TextoUtf8(S.Pas)), function(const L: string): Boolean
    begin
      Result := L.StartsWith('function Cuenta');
    end);
  Suya := '';
  var Hilo := EnHilo(procedure
    begin
      Suya := S.Llama('delphi_rename_symbol', ['path', S.Pas, 'line', Linea, 'character', 9, 'newname', 'Cuantos', 'mode', 'apply'], True);
    end);
  Hilo.Start;
  var Visto := '';
  var N := 0;
  // un ancla que no existe: negada tambien si la dejan pasar, y no escribe nada
  while Hilo.Vivo and (Visto = '') do
  begin
    R := S.Llama('delphi_edit', ['path', S.Pas, 'old', 'esta linea no existe', 'new', 'x'], False, 'agente-b');
    Inc(N);
    if Es(R, SR_SYS_OPERACION_EN_CURSO_FMT) then
      Visto := R;
    Sleep(50);
  end;
  Hilo.Espera(300);
  Check('P5 editar el fichero de un rename apply en marcha: SYS-043 (ROJO sin el arreglo)', Visto.Contains('delphi_rename_symbol'),
    Dice([N, Copy(R, 1, 200), Copy(Suya, 1, 300)]));
  Check('P5 ...y el rename acaba bien', not Fallo(Suya) and (Veces('function Cuantos: Integer;', Crudo(S.Pas)) = 2), Copy(Suya, 1, 2000));
end;

procedure TPlazoConLatidos138.P6(S: TServidorDe138);
var
  Dijo: array[0..3] of string; // el build, la suelta, la de la tanda y la que late
  Tardo: array[0..3] of Double;
  Dos, Tres, Suya: string;
begin
  Suya := ExtractFileDir(S.Dfm);
  Dos := Suya + '\UDos.dfm';
  Tres := Suya + '\UTres.dfm';
  for var Otro in [Dos, Tres] do
  begin
    var R := S.Llama('delphi_create', ['kind', 'form-vcl', 'name', ChangeFileExt(ExtractFileName(Otro), ''), 'project', Suya + '\App.dproj']);
    Comprueba(Format('fixture: otro form (%s)', [ExtractFileName(Otro)]), not Fallo(R) and TFile.Exists(Otro), Copy(R, 1, 200));
  end;
  var Lento := ExtractFileDir(Suya) + '\Lento';
  var Rc := S.Llama('delphi_create', ['kind', 'project-console', 'name', 'Lento', 'dir', Lento]);
  Comprueba('fixture: el proyecto que compila', not Fallo(Rc), Copy(Rc, 1, 200));
  for var I := 0 to High(Dijo) do
    Tardo[I] := 0;
  var Hilos := EnHilos(4, procedure(I: Integer)
    begin
      var T0 := Segundos;
      case I of
        0: Dijo[I] := S.Llama('delphi_build', ['project', Lento + '\Lento.dproj'], True);
        1: Dijo[I] := S.Llama('delphi_designer', ['command', 'set', 'path', S.Dfm, 'component', 'Viejo', 'prop', 'Caption', 'value',
          'tras la cola']);
        2: Dijo[I] := S.Llama('delphi_designer', ['command', 'insert', 'path', Dos, 'items', S.Tanda(2)]);
      else
        Dijo[I] := S.Llama('delphi_designer', ['command', 'insert', 'path', Tres, 'classname', 'TButton', 'component', 'B'], True);
      end;
      Tardo[I] := Segundos - T0;
    end);
  Hilos[0].Start;
  var Parados: TArray<Integer> := nil;
  while Hilos[0].Vivo and (Parados = nil) do
    for var P in HijosDe(S.Proc.Pid, 'MSBuild.exe') do
      if Suspende(P) then
        Parados := Parados + [P];
  var Antes := Crudo(S.Dfm);
  var AntesDos := Crudo(Dos);
  try
    for var I := 1 to High(Hilos) do
      Hilos[I].Start;
    Sleep(Round((SinLatido + 2) * 1000));
  finally
    for var P in Parados do
      Reanuda(P);
  end;
  for var H in Hilos do
    H.Espera(300);
  Comprueba('fixture: el build estuvo parado y acabo bien', (Parados <> nil) and TJson.De(Dijo[0])['success'].Si,
    Dice([Length(Parados), Copy(Dijo[0], 1, 300)]));
  Comprueba('P6 una edicion que espero su turno mas de lo que aguanta su cliente lo dice: DSGN-290 (ROJO en la 1.40.0: DSGN-185)',
    Es(Dijo[1], SR_DESIGNER_ESPERO_SU_TURNO_FMT) and (Tardo[1] >= SinLatido) and (Crudo(S.Dfm) = Antes),
    Dice([Format('%.1f s', [Tardo[1]]), Copy(Dijo[1], 1, 300)]));
  Comprueba('P6 ...y una tanda, sin mandar partirla (ROJO en la 1.40.0: DSGN-254)', Es(Dijo[2], SR_DESIGNER_ESPERO_SU_TURNO_FMT) and
    (Crudo(Dos) = AntesDos), Dice([Format('%.1f s', [Tardo[2]]), Copy(Dijo[2], 1, 300)]));
  Comprueba('P6 ...y la de un cliente que late se escribe en cuanto le toca', not Fallo(Dijo[3]) and
    Crudo(Tres).Contains('object B: TButton') and (Tardo[3] >= SinLatido), Dice([Format('%.1f s', [Tardo[3]]), Copy(Dijo[3], 1, 300)]));
  var R := S.Llama('delphi_designer', ['command', 'set', 'path', S.Dfm, 'component', 'Viejo', 'prop', 'Caption', 'value', 'tras la cola']);
  Comprueba('P6 ...y repetida, entra', not Fallo(R) and Crudo(S.Dfm).Contains('Caption = ''tras la cola'''), Copy(R, 1, 300));
end;

procedure TPlazoConLatidos138.Mide;
var
  Los: TArray<TServidorDe138>;
begin
  SinLatido := EnteroDelFuente('Server/Lsp.FormRender.pas', 'ESPERA_DEL_CLIENTE_MS') / 1000;
  UnaCarga := EnteroDelFuente('Server/Lsp.FormRender.pas', 'RENDER_TIEMPO_MS') / 1000;
  ConLatido := EnteroDelFuente('Server/Lsp.MemoriaDeLaLlamada.pas', 'ESPERA_CON_LATIDO_MS') / 1000;
  Cerrojo := TObject.Create;
  Los := nil;
  try
    for var Nombre in ['antiguo', 'moderno', 'colgado', 'cola'] do
    begin
      var Suya := Base + '\' + Nombre;
      CreaCarpeta(Suya);
      var Suyo := CopiaExe(Base + '\srv_' + Nombre, Ayudantes);
      EscribeDos(ExtractFileDir(Suyo) + '\settings.ini', Format('[Workspace.P]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Suya]));
      var Puerto := PuertoLibre;
      Los := Los + [TServidorDe138.Create(ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1'], Suyo), Puerto, Nombre)];
      Los[High(Los)].Prepara(Suya);
    end;
    var Hilos := EnHilos(4, procedure(I: Integer)
      begin
        if I = 0 then
          P1(Los[0])
        else if I = 1 then
          P2(Los[1])
        else if I = 2 then
          P3(Los[2])
        else
          P6(Los[3]);
      end);
    for var H in Hilos do
      H.Start;
    for var H in Hilos do
      H.Espera;
    P5(Los[1]);
  finally
    for var S in Los do
    begin
      S.Suelta;
      S.Free;
    end;
    Cerrojo.Free;
  end;
end;

initialization
  Apunta('plazo_con_latidos_138', 'plazo con latidos 1.38', TPlazoConLatidos138);

end.
