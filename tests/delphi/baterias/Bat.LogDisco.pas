unit Bat.LogDisco;

{ E2E battery for the server's log ON DISK (1.5.0): logs\ next to the exe, the
  same in every host. Until 2026-09-26 only the tray's window wrote it, so the
  Windows Service - production since 2026-09-20 - ran six days without one line
  (logs\actual.log stopped on 2026-09-20 at 18:09). The disk now belongs to
  Lsp.LogSink, which TMcpHost starts in every mode; this battery drives the two
  terminal modes (the service and the tray build the very same TMcpHost).

    A  stdio: actual.log exists and grows WHILE the process lives (~0,5 s), a
       password never reaches it, and a clean exit leaves its "parado" line
    B  --http killed from outside: what it logged is already on disk
    C  rotation: a block every [Log] LinesPerFile lines is actual.log RENAMED,
       the newest [Log] MaxFiles blocks stay (by the namer's order: "-2" is
       newer than its first), and a .log the namer would not compose is never
       touched
    D  a junction planted at logs\ -> a victim OUTSIDE: nothing is written or
       pruned there, and the server keeps answering
    E  two processes with the same exe write the same actual.log at once: no
       line is lost and none is cut into another
    F  a base64 run (an inline capture travels inside the response) is not
       kept: a mark with its size stays, and the rest of the line is whole
    G  every line goes through the secrets masker, the RESPONSE too (the
       transports masked only the request)

  De tests\python\test_log_disco.py. }

interface

implementation

uses
  System.Classes, Bat.Maquina, Bat.BancoRename.Proyectos, System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TLogDisco = class(TPrueba)
  strict private
    Logs, Vivo_: string;
    function Texto_: string;
    function LlegaAlLog(const ATexto: string; ASegundos: Double = 3): Boolean;
    function LaLinea(const A, B: string): string;
    function Bloques: TArray<string>;
    function LosTextos(const ABloques: TArray<string>): string;
    procedure Marca_(ACliente: TCliente; const ANombre: string);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TLogDisco.SitioDelExe: string;
begin
  Result := '';
end;

{ El actual.log, tal como esta en el disco con el proceso vivo. }
function TLogDisco.Texto_: string;
begin
  Result := '';
  if not TFile.Exists(Vivo_) then
    Exit;
  try
    Result := DeUtf8(Crudo(Vivo_));
  except
    on EFOpenError do
      Result := ''; // lo estan renombrando
  end;
end;

function TLogDisco.LlegaAlLog(const ATexto: string; ASegundos: Double): Boolean;
begin
  var Fin := Segundos + ASegundos;
  repeat
    Result := Texto_.Contains(ATexto);
    if not Result then
      Sleep(100);
  until Result or (Segundos > Fin);
end;

function TLogDisco.LaLinea(const A, B: string): string;
begin
  Result := Primero(Lineas(Texto_), function(const L: string): Boolean
    begin
      Result := L.Contains(A) and ((B = '') or L.Contains(B)); // en Delphi, ninguna cadena contiene la vacia
    end);
end;

{ Lo que compone el nombrador del servidor: sin sufijo, o -2, -3... (nunca -1 ni -01). }
function TLogDisco.Bloques: TArray<string>;
begin
  Result := LosQue(Nombres(Logs), function(const N: string): Boolean
    begin
      Result := TRegEx.IsMatch(N, '^\d{8}-\d{6}(-([2-9]|[1-9]\d+))?\.log$');
    end);
end;

function TLogDisco.LosTextos(const ABloques: TArray<string>): string;
begin
  Result := '';
  for var N in ABloques do
    Result := Result + DeUtf8(Crudo(Logs + '\' + N));
end;

procedure TLogDisco.Marca_(ACliente: TCliente; const ANombre: string);
begin
  ACliente.Call('delphi_help', ['command', 'tool', 'name', ANombre]);
end;

procedure TLogDisco.Mide;
const
  CORTITA = 'QUJDREVGR0hJSktMTU5PUFFSU1RVVldYWVo0MTIz';
begin
  Logs := Base + '\logs';
  Vivo_ := Logs + '\actual.log';
  var Ini := Base + '\settings.ini';
  var Entorno: TArray<string> := ['DELPHI_MCP_ROOTS=' + Base];
  // las del arranque y la de la parada, por sus formatos (texto NUESTRO: Lsp.Texts), no copiadas en ingles
  var Parado := TrozoDeFormato(SL_SYS_PARADO_FMT, -1);
  var LogEnDisco := TrozoDeFormato(SL_SYS_LOG_EN_DISCO_FMT, 0);
  // A: stdio, salida limpia
  Arranca(Entorno, 120, '', '', 'log-battery');
  Check('A actual.log aparece junto al exe con el proceso VIVO', LlegaAlLog(LogEnDisco, 8), Junta(Nombres(Base)));
  Check('A el arranque dice donde esta el log (la misma nota en los tres modos)', TraeTodas(Texto_, [LogEnDisco,
    TrozoDeFormato(SL_SYS_LOG_EN_DISCO_FMT, 1), TrozoDeFormato(SL_SYS_SERVICE_STDIO_FMT, -1)]), Cola(Texto_, 400));
  Marca_(Srv, 'MARCA-VIVA-1');
  Check('A una peticion llega a disco en ~medio segundo, sin salir el proceso', LlegaAlLog('MARCA-VIVA-1'), Cola(Texto_, 300));
  Llama('delphi_help', ['command', 'tool', 'name', 'delphi_read', 'password', 'SECRETO-LOG-123']);
  Check('A una contrasena NUNCA llega al log (el enmascarador de siempre)', LlegaAlLog('"password"') and not Texto_.Contains('SECRETO-LOG-123'),
    Copy(LaLinea('password', ''), 1, 300));
  Check('A antes de salir no hay linea de parada', (Texto_ <> '') and not Texto_.Contains(Parado));
  // F: una tira base64 (600 simbolos, con la barra escapada como la manda JSON) y una palabra corta del mismo alfabeto que NO es una
  // tira
  var Bytes_ := '';
  for var I := 0 to 511 do
    Bytes_ := Bytes_ + Char(I and $FF);
  var Blob := Copy(EnBase64(Bytes_), 1, 600);
  var Escapada := Blob.Replace('/', '\/');
  (Srv as TStdio).Cruda('{"jsonrpc":"2.0","id":7001,"method":"tools/call","params":{"name":"delphi_help","arguments":{"command":"tool",' +
    '"name":"MARCA-B64","data":"' + Escapada + '","corta":"' + CORTITA + '"}}}', 7001);
  LlegaAlLog('MARCA-B64');
  var Linea := LaLinea('MARCA-B64', '');
  Check('F fixture: la tira lleva barras escapadas', (Length(Blob) = 600) and Blob.Contains('/') and Escapada.Contains('\/'));
  Check('F una tira base64 no llega al log: queda su marca con el tamano', Linea.Contains('[base64: 600 chars]') and
    not Linea.Contains(Copy(Blob, 101, 60)) and not Linea.Contains(Copy(Escapada, 101, 60)), Copy(Linea, 1, 300));
  Check('F el resto de la linea queda entero (una palabra corta del alfabeto no es una tira)', Linea.Contains('"corta":"' + CORTITA + '"') and
    Linea.Contains('"name":"MARCA-B64"'), Copy(Linea, 1, 300));
  // G: la RESPUESTA que registra el transporte ("Sent:") no pasaba por el enmascarador. Un lint de estilos contesta un objeto con un
  // campo "token" (el de diseno que falta en un tema): sin escapar, en structuredContent.
  var Est := Base + '\estilos';
  CreaCarpeta(Est);
  EscribeCrudo(Est + '\Min.style', 'object TStyleContainer'#10'  object TLayout'#10'    StyleName = ''uno'''#10'  end'#10'end'#10);
  EscribeDos(Est + '\tokens.ini', '[claro]'#10'MARCA-TOK=1'#10'[oscuro]'#10'OTRO=1'#10);
  Llama('delphi_styles', ['path', Est, 'command', 'lint']);
  LlegaAlLog('tokensMissing');
  Linea := LaLinea('tokensMissing', '"token"');
  Check('G fixture: la respuesta del lint esta en el log con su campo "token"', Linea <> '', Cola(Texto_, 300));
  Check('G la respuesta registrada pasa por el enmascarador: "token":"***", nunca el valor', Linea.Contains('"token":"***"') and
    not Linea.Contains('"token":"MARCA-TOK"'), Copy(Linea, 1, 400));
  Cierra(Srv);
  Check('A salida limpia: queda la linea "parado" (la cola de la sesion llega a disco)', Texto_.Contains(Parado), Cola(Texto_, 300));
  // B: --http matado desde fuera
  Borra(Logs);
  var Port := PuertoLibre;
  var H := ArrancaHttp(Port, Entorno);
  var EnHttp := TrozoDeFormato(SL_SYS_SERVICE_HTTP_FMT, 1, [IntToStr(Port)]);
  Check('B --http: el arranque esta en disco con el proceso vivo', LlegaAlLog(SL_SYS_READY_CTRL_STOP, 8) and Texto_.Contains(EnHttp),
    Cola(Texto_, 300));
  // matado DE VERDAD (Para le pide que pare, y escribe su ": stopped"); y lo que deja en la tabla de atomos, recogido
  MataAlHijo(H.Pid);
  Check('B matado desde fuera: lo registrado sigue ahi (no hace falta salir bien)', Texto_.Contains(EnHttp) and not Texto_.Contains(Parado),
    Cola(Texto_, 300));
  Para(H);
  // C: rotacion, poda y el nombrador
  Borra(Logs);
  CreaCarpeta(Logs);
  // (revisor de baterias, 18-oct-2026) MaxFiles=2: con 3, el orden del nombrador y el ALFABETICO se quedaban con los mismos dos falsos
  // ('-' va antes que '.'); con 2 y un bloque nuevo, el nombrador guarda el "-2" y el alfabetico guardaria 000001.log
  EscribeDos(Ini, '[Log]'#10'LinesPerFile=100'#10'MaxFiles=2'#10);
  var Ajenos: TArray<string> := ['notas.log', '20200101-000002-01.log', 'x20200101-000000.log', '20200101-000003-1.log'];
  for var N in ['20200101-000000.log', '20200101-000001.log', '20200101-000001-2.log'] + Ajenos do
    EscribeDos(Logs + '\' + N, 'viejo ' + N + #10);
  Arranca(Entorno, 120, '', '', 'log-battery');
  var Nuevos: TArray<string> := nil;
  for var I := 0 to 399 do
  begin
    Marca_(Srv, Format('ROTA-%.3d', [I]));
    if I mod 25 <> 24 then
      Continue;
    Sleep(800);
    Nuevos := LosQue(Bloques, function(const N: string): Boolean
      begin
        Result := not N.StartsWith('2020');
      end);
    if Nuevos <> nil then
      Break;
  end;
  Check('C un bloque cada LinesPerFile lineas, con el proceso vivo', Nuevos <> nil, Junta(Bloques));
  var TBloques := LosTextos(Nuevos);
  Check('C el bloque ES la cola en vivo renombrada: empieza en el arranque de esta ejecucion', TBloques.Contains(LogEnDisco) and
    TBloques.Contains('ROTA-000'), Copy(TBloques, 1, 200));
  Marca_(Srv, 'TRAS-CORTE');
  Check('C tras el corte, lo nuevo va a un actual.log nuevo (nada se pierde en el corte)', LlegaAlLog('TRAS-CORTE') and
    not Texto_.Contains('ROTA-000'), Copy(Texto_, 1, 200));
  var Todos_ := Bloques;
  Check('C se guardan los MaxFiles (2) bloques mas nuevos', Length(Todos_) = 2, Junta(Todos_));
  Check('C el mas viejo se poda', (Todos_ <> nil) and not MatchStr('20200101-000000.log', Todos_), Junta(Todos_));
  var Quedan := LosQue(Todos_, function(const N: string): Boolean
    begin
      Result := N.StartsWith('2020');
    end);
  Check('C premisa del orden: un solo bloque nuevo (queda sitio para UN falso)', Length(Nuevos) = 1, Junta(Nuevos));
  Check('C orden del nombrador: el "-2" es MAS NUEVO que su primero (se queda el, no 000001.log)', Iguales(Quedan, ['20200101-000001-2.log']),
    Junta(Quedan));
  Check('C un .log que el nombrador no compone NUNCA se toca', Menos(Ajenos, Nombres(Logs)) = nil, Junta(Nombres(Logs)));
  Cierra(Srv);
  Borra(Ini);
  // D: junction plantado en logs\ hacia una victima de FUERA
  Borra(Logs);
  var Victima := OtraCarpeta('log_disco_victima');
  EscribeDos(Victima + '\20200101-000000.log', 'VICTIMA'#10);
  EscribeDos(Victima + '\dato.txt', 'dato'#10);
  var Antes := Foto(Victima);
  Check('D fixture: logs\ es un junction a la victima', Junction(Logs, Victima) and EsEnlace(Logs));
  EscribeDos(Ini, '[Log]'#10'LinesPerFile=100'#10'MaxFiles=1'#10);
  try
    Arranca(Entorno, 120, '', '', 'log-battery');
    var Vivas := 0;
    for var I := 0 to 149 do
      Inc(Vivas, Ord(TJson.De(Srv.Entera('tools/call', Obj(['name', 'delphi_help', 'arguments', Obj(['command', 'tool', 'name',
        Format('J-%.3d', [I])])]))).Algo));
    Sleep(1500);
    Cierra(Srv);
    Check('D el servidor sigue contestando con el log bloqueado', Vivas = 150, IntToStr(Vivas));
    Check('D la victima sale INTACTA: ni actual.log ni bloques nuevos, nada podado', Iguales(Foto(Victima), Antes), Junta(Nombres(Victima)));
  finally
    QuitaCarpeta(Logs);
    Borra(Ini);
  end;
  // E: dos procesos, el mismo actual.log
  var Los: array [0 .. 1] of TCliente;
  Los[0] := Arranca(Entorno, 120, '', '', 'log-battery-a');
  Los[1] := Arranca(Entorno, 120, '', '', 'log-battery-b');
  var Hilos := EnHilos(2, procedure(G: Integer)
    begin
      for var I := 0 to 39 do
        Marca_(Los[G], Format('MARCA-P%d-%.2d', [G + 1, I]));
    end);
  for var Uno in Hilos do
    Uno.Start;
  for var Uno in Hilos do
    Uno.Espera;
  Cierra(Los[0]);
  Cierra(Los[1]);
  var T := Texto_ + LosTextos(Bloques);
  var Faltan := LosQue(CadaNumero(0, 79, function(I: Integer): string
    begin
      Result := Format('MARCA-P%d-%.2d', [1 + I div 40, I mod 40]);
    end), function(const M: string): Boolean
    begin
      Result := not T.Contains(M);
    end);
  Check('E dos escritores a la vez: no se pierde ninguna linea', Faltan = nil, Junta(Copy(Faltan, 0, 5)));
  var Rotas_ := LosQue(Lineas(T), function(const L: string): Boolean
    begin
      Result := L.Contains('MARCA-P') and not L.StartsWith('[');
    end);
  Check('E ninguna linea cortada dentro de otra', Rotas_ = nil, Junta(Copy(Rotas_, 0, 2)));
  Check('E las dos salidas limpias dejan su "stopped", una cada una', Veces(Parado, T) = 2, IntToStr(Veces(Parado, T)));
end;

initialization
  Apunta('log_disco', 'log-disco battery', TLogDisco);

end.
