unit Bat.BuzonWorkspace;

{ Bateria de la 1.18.0 (8.5): el buzon de cada workspace.

  David, 10-oct-2026: "la misma estructura actual pero separada por workspace",
  "el workspace lo detectamos nosotros". reports\<workspace>\<agente>\ y
  messages\<workspace>\<agente>\, con la carpeta del workspace por el TOKEN de
  la sesion (BuzonDeInformes / BuzonDeMensajes, Lsp.Casa), nunca por un
  parametro; y delphi_report command=list|read, la via de operador: los
  informes del propio workspace, sin moverlos ni borrarlos.

    W1  un informe cae en reports\<workspace>\<agente>\ (el del token)
    W2  dos workspaces cuyo nombre da el mismo slug ('Hermes VM', 'Hermes-VM')
        no comparten carpeta
    W3  list: los del propio workspace por carpeta de agente, el mas nuevo
        primero; nada de otro
    W4  read: uno entero, por las dos formas del nombre, y se queda donde estaba
    W5  read de un informe de OTRO workspace: REPORT-008, nada leido
    W6  read con nombres que no son de un informe del buzon (.., absoluto,
        settings.ini, dos carpetas): REPORT-012 (no es un nombre de informe;
        008 hasta la 1.18.0), nada leido
    W7  una carpeta de agente que es una union a una victima de fuera: list no
        la ensena y read la niega
    W8  el correo de un workspace no lo ve ni lo consume otro (check, read y la
        linea PENDING)
    W9  el token de LECTURA del workspace lista y lee lo suyo
    W10 command desconocido REPORT-006, read sin name REPORT-007, report sin
        message REPORT-002 (message ya no es "required" en el esquema)
    W11 la carpeta de un agente del formato de ANTES con el nombre de un
        workspace (reports\uno\, de todos los tokens) no es el buzon de 'Uno':
        list no la ensena y read no la lee (revisor de version de la 1.18.0)
    W12 sin agent= y con nombre en el saludo: la carpeta de ese nombre (F1-9)
    W13 read por el nombre SOLO (lo que REPORT-012 ofrece) de un informe que
        esta en la carpeta de su agente: lo lee (contestaba REPORT-008; Hermes,
        completo de la 1.29); el de la union hacia fuera sigue sin leerse
    W14 el nombre solo en DOS carpetas de agente: REPORT-014 las nombra como
        list las ensena y no lee ninguno

  De tests\python\test_buzon_workspace.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  SECRETO = '20260101-000000-bug-secreto.md';
  VIEJO = '20260101-000000-bug-viejo.md';

type
  TBuzonWorkspace = class(TPrueba)
  strict private
    Port: Integer;
    function Cliente_(const Token: string; const Agente: string): TCliente;
    function Md(const Dir: string): TArray<string>;
    function Informe(const C: TCliente; const Mensaje: string; const Titulo: string; const Agente: string = ''; const Kind: string = 'bug'): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TBuzonWorkspace.SitioDelExe: string;
begin
  Result := '';
end;

function TBuzonWorkspace.Cliente_(const Token: string; const Agente: string): TCliente;
begin
  Result := OtraSesion(Cliente(Port, Token), Agente);
end;

function TBuzonWorkspace.Md(const Dir: string): TArray<string>;
begin
  Result := Ordena(Ficheros(Dir, '*.md'));
end;

function TBuzonWorkspace.Informe(const C: TCliente; const Mensaje: string; const Titulo: string; const Agente: string = ''; const Kind: string = 'bug'): string;
begin
  var A := Obj(['message', Mensaje, 'title', Titulo, 'kind', Kind]);
  if Agente <> '' then
    Anade(A, ['agent', Agente]);
  Result := C.Call('delphi_report', A);
end;

procedure TBuzonWorkspace.Mide;
var
  Que: string;
begin
  var Raiz1 := Base + '\raiz-uno';
  var Raiz2 := Base + '\raiz-vm';
  var Raiz3 := Base + '\raiz-vm2';
  for var R in [Raiz1, Raiz2, Raiz3] do
    CreaCarpeta(R);
  var WS1 := 'Uno';
  var WS2 := 'Hermes VM';
  var WS3 := 'Hermes-VM';
  var T1 := 'buzon-uno';
  var T1ro := 'buzon-uno-ro';
  var T2 := 'buzon-vm';
  var T3 := 'buzon-vm2';
  EscribeDos(Base + '\settings.ini',
    Format('[Workspace.%s]'#10'Token=%s'#10'ReadOnlyToken=%s'#10'Roots=%s'#10#10, [WS1, T1, T1ro, RAIZ1]) +
    Format('[Workspace.%s]'#10'Token=%s'#10'Roots=%s'#10#10, [WS2, T2, RAIZ2]) +
    Format('[Workspace.%s]'#10'Token=%s'#10'Roots=%s'#10, [WS3, T3, RAIZ3]));
  var Reports := Base + '\' + INFORMES;
  var Messages := Base + '\messages';
  var Victima := OtraCarpeta('buzon-workspace-victima');
  Escribe(Victima + '\' + SECRETO, Crlf('''
    # x

    SECRETO-DE-FUERA

    '''));
  // W11: un informe del formato de antes (reports\<agente>\) de un agente 'uno'
  CreaCarpeta(Reports + '\uno');
  Escribe(Reports + '\uno\' + VIEJO, Crlf('''
    # x

    VIEJO-DE-OTRO-TOKEN

    '''));
  Port := PuertoLibre;
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  var Union := Buzon(Reports, 'victima', WS1);
  try
    var C1: TCliente := Cliente_(T1, 'hermes');
    var C2: TCliente := Cliente_(T2, 'hermes');
    var C3: TCliente := Cliente_(T3, 'hermes');
    // W1
    var RLeido := Informe(C1, 'informe de uno', 'de uno', 'hermes');
    var B1 := Buzon(Reports, 'hermes', WS1);
    // la carpeta que el SERVIDOR creo, por su nombre en disco y lo que tiene dentro, como W2: comparar la ruta del helper con
    // un literal no media al servidor (B1 sale del helper y el literal tambien)
    var DeUno := Md(Reports + '\Workspace.uno\hermes');
    Check('W1 el informe cae en reports\<workspace>\<agente> (el workspace, el del token)', Abre(RLeido, SN_REPORT_OK_FMT) and
      (Length(Md(B1)) = 1) and MatchStr('Workspace.uno', Nombres(Reports)) and (Length(DeUno) = 1) and
      TextoUtf8(DeUno[0]).Contains('informe de uno') and not Existe(Reports + '\hermes'),
      Dice([Copy(RLeido, 1, 150), B1, Junta(Nombres(Reports))]));
    // W2
    var R2 := Informe(C2, 'informe de vm', 'de vm', 'hermes');
    var R3 := Informe(C3, 'informe de vm2', 'de vm2', 'hermes');
    var B2 := Buzon(Reports, 'hermes', WS2);
    var B3 := Buzon(Reports, 'hermes', WS3);
    // la carpeta que el SERVIDOR creo, por su nombre en disco (listdir distingue mayusculas) y por lo que tiene dentro:
    // comparar el helper con un literal no media al servidor, y B3 sale del mismo helper
    var DeVm2 := Md(Reports + '\Workspace.hermes-vm\hermes');
    Check('W2 "Hermes VM" y "Hermes-VM" (el mismo slug) no comparten carpeta', Abre(R2, SN_REPORT_OK_FMT) and
      Abre(R3, SN_REPORT_OK_FMT) and (B2.ToLower <> B3.ToLower) and (Length(Md(B2)) = 1) and (Length(Md(B3)) = 1) and
      MatchStr('Workspace.hermes-vm', Nombres(Reports)) and (Length(DeVm2) = 1) and
      TextoUtf8(DeVm2[0]).Contains('informe de vm2'), Dice([Junta(Nombres(Reports)), Junta(Md(B2)), Junta(Md(B3))]));
    // W3 sin agent= y SIN nombre en el saludo, la raiz: con un nombre, su carpeta (F1-9 de la 1.29, como delphi_messages); la
    // identidad propia de la sesion sin nombre no es una carpeta
    Informe(Cliente_(T1, ''), 'sin agente', 'raiz', '', 'question');
    Informe(C1, 'de codex', 'otro', 'codex', 'suggestion');
    // otro segundo: el nombre empieza por la hora
    Sleep(1100);
    Informe(C1, 'el mas nuevo', 'nuevo', 'hermes');
    RLeido := C1.Call('delphi_report', ['command', 'list']);
    var J := TJson.De(RLeido);
    var Ents: TArray<TJson>;
    if J.Algo then
      Ents := DeCadaGrupo(J)
    else
      Ents := nil;
    var Dirs := Ordena(Menos(Cada(Ents, function(const E: TJson): string
begin
  Result := ExtractFileDir(E.Debe('path').Txt);
end), nil));
    var DeHermes := LosQue(Ents, function(const E: TJson): Boolean
begin
  Result := (ExtractFileDir(E.Debe('path').Txt) = 'hermes');
end);
    // sin '.\\' delante (A31)
    Check('W3 list: los 4 del propio workspace por carpeta de agente, el mas nuevo primero, nada de otro',
      (J['total'].Num = 4) and Iguales(Dirs, ['.', 'codex', 'hermes']) and (Length(DeHermes) = 2) and
      DeHermes[0].Debe('name').Trae('nuevo') and not Alguno(Ents, function(const E: TJson): Boolean
begin
  Result := E.Debe('name').Trae('vm');
end), Copy(RLeido, 1, 600));
    // W4
    var Nuevo := (if DeHermes <> nil then DeHermes[0].Debe('path').Txt else '?');
    RLeido := C1.Call('delphi_report', ['command', 'read', 'name', Nuevo]);
    var RB := C1.Call('delphi_report', ['command', 'read', 'name', '.\' + Nuevo]);
    var RC := C1.Call('delphi_report', ['command', 'read', 'name', Nuevo.Replace('\', '/')]);
    Check('W4 read: el informe entero, por "hermes\x", ".\hermes\x" y "hermes/x", y se queda donde estaba',
      Abre(RC, SN_REPORT_LEIDO_FMT) and Abre(RLeido, SN_REPORT_LEIDO_FMT) and RLeido.Contains('el mas nuevo') and
      RLeido.Contains('Server version') and Abre(RB, SN_REPORT_LEIDO_FMT) and RB.Contains('el mas nuevo') and
      (Length(Md(B1)) = 2), Dice([Copy(RLeido, 1, 300), Copy(RB, 1, 200)]));
    // W5
    var Ajeno: string;
    if Md(B2) <> nil then
      Ajeno := 'hermes\' + ExtractFileName(Md(B2)[0])
    else
      Ajeno := 'hermes\?';
    RLeido := C1.Call('delphi_report', ['command', 'read', 'name', Ajeno]);
    Check('W5 read de un informe de OTRO workspace: REPORT-008 y nada leido', Rechazado(RLeido) and
      Es(RLeido, SR_REPORT_NO_ESTA_FMT) and not RLeido.Contains('informe de vm'), Copy(RLeido, 1, 300));
    // W6
    var DeVm: string;
    if Md(B2) <> nil then
      DeVm := Md(B2)[0]
    else
      DeVm := B2 + '\20260101-000000-bug-x.md';
    var Malos: TArray<string> := ['..\..\settings.ini', 'settings.ini', 'hermes\..\..\' +
      ExtractFileName(Buzon('', '', WS2)) + '\hermes\' + ExtractFileName(DeVm), DeVm, '..\' +
      ExtractFileName(Buzon('', '', WS2)) + '\hermes\' + ExtractFileName(DeVm), 'hermes\sub\' +
      (if (Md(B1) <> nil) then ExtractFileName(Md(B1)[0]) else 'x.md')];
    var Malas: TArray<string> := nil;
    for var N in Malos do
    begin
      RLeido := C1.Call('delphi_report', ['command', 'read', 'name', N]);
      // ni el contenido (un informe ajeno, settings.ini) ni, para un nombre relativo, donde vive la casa; el absoluto sale en
      // el eco de lo que tecleo el agente, enmascarado como todo. Ninguno tiene la forma de un informe: REPORT-012 lo dice sin
      // buscar nada (1.18.1; antes 008)
      if not (Es(RLeido, SR_REPORT_NOMBRE_FMT) and not RLeido.Contains('informe de') and not RLeido.Contains('Token=') and
        (EsAbsoluta(N) or not RLeido.Contains('delphi-mcp-tests'))) then
        Malas := Malas + [Junta([N, Copy(RLeido, 1, 200)])];
    end;
    Check(Format('W6 read con nombres que no son de un informe del buzon: REPORT-012 los %d, nada leido', [Length(Malos)]),
      Malas = nil, Junta(Malas));
    // W7
    Check('W7 la union de una carpeta de agente se planta', Junction(Union, Victima), Union);
    RLeido := C1.Call('delphi_report', ['command', 'list']);
    var Rr := C1.Call('delphi_report', ['command', 'read', 'name', 'victima\' + SECRETO]);
    Check('W7 una carpeta de agente que es una union hacia fuera: list no la ensena, read la niega',
      not RLeido.Contains('secreto') and (TJson.De(RLeido)['total'].Num = 4) and Es(Rr, SR_REPORT_NO_ESTA_FMT) and
      not Rr.Contains('SECRETO-DE-FUERA'), Dice([Copy(RLeido, 1, 300), Copy(Rr, 1, 200)]));
    // W8
    var M1 := Buzon(Messages, 'alice', WS1);
    var M2 := Buzon(Messages, 'alice', WS2);
    var Filas1: TArray<TArray<string>> := [
      [M1, 'uno'],
      [M2, 'vm']];
    for var Fila in Filas1 do
    begin
      var Dir := Fila[0];
      Que := Fila[1];
      CreaCarpeta(Dir);
      Escribe(Dir + '\' + Format('20261010-0900-para-%s.md', [Que]),
        Crlf(Format('# PARA-%s'#10#10'solo para %s'#10, [Que.ToUpper, Que])));
    end;
    var A1: TCliente := Cliente_(T1, 'alice');
    var A2: TCliente := Cliente_(T2, 'alice');
    var A3: TCliente := Cliente_(T3, 'alice');
    var Chk := A1.Call('delphi_messages', ['command', 'check']);
    // la linea PENDING sale del filtro de resultados: con el workspace de la peticion (el de VM, con correo, la ve) y solo con
    // el suyo (el de VM2 no)
    var Pend2 := A2.Call('delphi_help', []);
    var Pend3 := A3.Call('delphi_help', []);
    var Lee1 := A1.Call('delphi_messages', ['command', 'read']);
    Check('W8 el correo de un workspace no lo ve ni lo consume otro (check, read, PENDING)', Chk.Contains('para-uno') and
      not Chk.Contains('para-vm') and Es(Pend2, SN_MESSAGES_PENDING_FMT) and not Es(Pend3, SN_MESSAGES_PENDING_FMT) and
      Lee1.Contains('PARA-UNO') and not Lee1.Contains('PARA-VM') and (Md(M1) = nil) and (Length(Md(M2)) = 1),
      Dice([Copy(Chk, 1, 200), Cola(Pend2, 200), Cola(Pend3, 200), Copy(Lee1, 1, 200)]));
    // W9
    var Ro: TCliente := Cliente_(T1ro, 'hermes');
    RLeido := Ro.Call('delphi_report', ['command', 'list']);
    Rr := Ro.Call('delphi_report', ['command', 'read', 'name', Nuevo]);
    Check('W9 el token de LECTURA del workspace lista y lee lo suyo', (TJson.De(RLeido)['total'].Num = 4) and
      Rr.Contains('el mas nuevo'), Dice([Copy(RLeido, 1, 200), Copy(Rr, 1, 200)]));
    // W10
    var E1 := C1.Call('delphi_report', ['command', 'borra']);
    var E2 := C1.Call('delphi_report', ['command', 'read']);
    var E3 := C1.Call('delphi_report', ['title', 'sin mensaje']);
    Check('W10 command desconocido REPORT-006, read sin name REPORT-007, report sin message REPORT-002',
      Es(E1, SR_REPORT_COMMAND) and Es(E2, SR_REPORT_READ_SIN_NAME) and Es(E3, SR_REPORT_EMPTY),
      Dice([Copy(E1, 1, 120), Copy(E2, 1, 120), Copy(E3, 1, 120)]));
    // W11
    RLeido := C1.Call('delphi_report', ['command', 'list']);
    Rr := C1.Call('delphi_report', ['command', 'read', 'name', VIEJO]);
    Check('W11 la carpeta vieja reports\uno\ (de todos los tokens) no es el buzon del workspace Uno',
      not RLeido.Contains('viejo') and Es(Rr, SR_REPORT_NO_ESTA_FMT) and not Rr.Contains('VIEJO-DE-OTRO'),
      Dice([Copy(RLeido, 1, 300), Copy(Rr, 1, 200)]));
    // W12 (F1-9 de la 1.29): sin agent=, el nombre del saludo, como delphi_messages; en la raiz caia
    var Antes := Length(Md(B2));
    RLeido := Informe(C2, 'por el saludo', 'saludo');
    Check('W12 sin agent= y con nombre en el saludo: en reports\<workspace>\<ese nombre>, no en la raiz',
      Abre(RLeido, SN_REPORT_OK_FMT) and RLeido.Contains('hermes/') and (Length(Md(B2)) = Antes + 1) and
      (Md(ExtractFileDir(B2)) = nil), Dice([Copy(RLeido, 1, 200), Junta(Md(B2))]));
    // W13
    var Solo := ExtractFileName(Nuevo);
    RLeido := C1.Call('delphi_report', ['command', 'read', 'name', Solo]);
    var Rs := C1.Call('delphi_report', ['command', 'read', 'name', SECRETO]);
    Check('W13 read por el nombre solo de un informe de la carpeta de su agente: lo lee; el de la union, no',
      Abre(RLeido, SN_REPORT_LEIDO_FMT) and RLeido.Contains('el mas nuevo') and Es(Rs, SR_REPORT_NO_ESTA_FMT) and
      not Rs.Contains('SECRETO-DE-FUERA'), Dice([Copy(RLeido, 1, 300), Copy(Rs, 1, 200)]));
    // W14
    var Doble := '20260102-000000-bug-doble.md';
    var Filas2: TArray<TArray<string>> := [
      ['hermes', 'DE-HERMES'],
      ['codex', 'DE-CODEX']];
    for var Fila in Filas2 do
    begin
      var Ag := Fila[0];
      Que := Fila[1];
      Escribe(Buzon(Reports, Ag, WS1) + '\' + Doble, Crlf(Format('# x'#10#10'%s'#10, [Que])));
    end;
    RLeido := C1.Call('delphi_report', ['command', 'read', 'name', Doble]);
    Check('W14 el nombre solo en dos carpetas de agente: REPORT-014 las nombra como list, nada leido', Rechazado(RLeido) and
      Es(RLeido, SR_REPORT_VARIOS_FMT) and RLeido.Contains(' hermes\' + Doble) and RLeido.Contains(' codex\' + Doble) and
      not RLeido.Contains('DE-HERMES') and not RLeido.Contains('DE-CODEX'), Copy(RLeido, 1, 300));
    // W15 (P10 de la 1.29.1): sin title se guarda, y ahora lo dice; con title, no (W1 lo lleva)
    RLeido := Informe(C1, 'informe sin titulo', '', 'sintitulo');
    Check('W15 un informe sin title se guarda y REPORT-015 lo dice; con title no sale', Abre(RLeido, SN_REPORT_OK_FMT) and
      Es(RLeido, SN_REPORT_SIN_TITULO) and (Length(Md(Buzon(Reports, 'sintitulo', WS1))) = 1) and
      not Es(R2, SN_REPORT_SIN_TITULO), Copy(RLeido, 1, 300));
    // W16 (P11 de la 1.29.1): delphi_workspace dice el nombre de agente, el de su carpeta de informes y mensajes
    var W := TJson.Cargado(C1.Call('delphi_workspace', []));
    Check('W16 delphi_workspace dice "agent", el nombre de su carpeta en delphi_messages y delphi_report',
      (W['agent'].Txt = 'hermes') and TDirectory.Exists(Buzon(Reports, W['agent'].Txt, WS1)), Copy(W.Txt, 1, 300));
    // W17 (hallazgo 10 del revisor de la 1.29.1): un .md VACIO es un nombre reservado cuyo texto aun se escribe
    // (EscribeDocumentoNuevo): leerlo entregaba un mensaje vacio, lo borraba, y el texto llegaba otra vez despues
    EscribeCrudo(M1 + '\20261011-0900-reservado.md', '');
    Escribe(M1 + '\20261011-0901-normal.md', Crlf('''
      # NORMAL

      entregado

      '''));
    Chk := A1.Call('delphi_messages', ['command', 'check']);
    var LeeUno := A1.Call('delphi_messages', ['command', 'read']);
    Check('W17 un mensaje vacio (reservado, a medio escribir) ni se cuenta ni se entrega, y no se borra',
      Chk.Contains('normal') and not Chk.Contains('reservado') and LeeUno.Contains('NORMAL') and
      not LeeUno.Contains('reservado') and TFile.Exists(M1 + '\20261011-0900-reservado.md') and
      not Existe(M1 + '\20261011-0901-normal.md'), Dice([Copy(Chk, 1, 300), Copy(LeeUno, 1, 300)]));
  finally
    // la union como union: lo de detras no se toca
    Borra(Union);
    Para(Proc);
  end;
  Check('W7 la victima de fuera sigue intacta', Existe(Victima + '\' + SECRETO));
end;

initialization
  Apunta('buzon_workspace', 'buzon-workspace battery', TBuzonWorkspace);

end.
