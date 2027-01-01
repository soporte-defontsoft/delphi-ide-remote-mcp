unit Bat.InformesFable130;

{ Lo que pidieron los informes de Fable (26 y 27-nov-2026, VM con la 1.29.3), de punta a punta por el protocolo.

  H1  delphi_build con mas de 50 hints: su tope, la cuenta de todos y la nota de como verlos (BUILD-080). Solo
      hintsTotal no lo decia: un agente conto 50 de 59 sin saber si los 9 eran justo los suyos.
  F1  delphi_build files=<mascaras>: warnings y hints solo de esos ficheros, contados los demas (BUILD-081); los
      errores siempre enteros; con quiet tambien (el log de avisos de msbuild se escribe en quiet); una mascara
      mala se niega antes de compilar (WS-005 / WS-006, que nombran files); sin files=, todo como antes.
  E1  delphi_edit edits: un ancla unica en el fichero de antes del lote que aparece dos veces al tocarle, porque
      una entrada anterior escribio otra copia: la negativa (EDIT-015 de bloque, EDIT-077 de una linea) dice en que
      linea esta en el fichero de antes y como elegir; con occurrence 1 cae en la del original. Lo que ya
      funcionaba: editar lo que escribio la entrada anterior, y la repetida en el original (EDIT-130).
  M1  delphi_move: un renombrado (un fichero, una carpeta a un dest que no existe) no copia nada a la papelera;
      la mezcla en una carpeta que ya existe conserva su copia (FILE-028), con su contenido.
  F2  delphi_edit / delphi_textedit edits con "from": lineas del DISCO como el new de una entrada (con "new",
      en su linea ((from))) y "replace" literal: dos metodos de una unidad CP1252 a una UTF-8, byte a byte y con
      su acento; un bloque movido dentro del mismo fichero con su borrado en UNA tanda (from lee el fichero de
      antes del lote); la linea en blanco final de lo tomado se queda; y las negativas (rango, sin marca, replace
      sin casar, con delete, replace sin from, from mal formado, una ruta fuera de la jaula) sin escribir nada.
  L1  delphi_designer layout component=X: solo X y lo suyo (cajas, lo juzgado que los nombra, clean), y una X que
      el form no tiene se niega; sin component, todo como antes.
  D1  delphi_list dirs=true sizes=true: ficheros, bytes y fecha por subcarpeta, con lo que esconde un listado
      (lo compilado) aparte; hash=true: el sha256 de cada fichero, el mismo para dos iguales; y cada uno solo en
      su modo (LIST-015).
  B50 BUILD-050 nombra la carpeta de la biblioteca de ESTA maquina que acaba igual (la instalacion del IDE).
  R20 RUN-020 dice que deploy y remote-run llegan cuando RemoteHosts nombra el host; si no lo nombra, PAS-033
      contesta antes (medido).
  A1  delphi_adb double-tap, drag, type y screenshot region=, contra un adb de mentira que apunta su linea de
      ordenes cruda: el argv lo trocea WINDOWS (CommandLineToArgvW, el juez del CRT que lee adb.exe) y la orden
      del dispositivo la trocea shlex como su sh; lo que escribiria input text (su %s es un blanco) es el texto
      pedido, comillas, $, ` y barras incluidos. Lo no ASCII, negado por su nombre sin tocar nada (ADB-039); un
      fallo mudo de adb pregunta get-state y lo dice (ADB-037/038). Medido en vivo en una Tab S6 Lite el
      27-nov-2026 (dblclick, 29 movimientos, el texto entero) con la sonda sonda_adb_gestos_vivo.py del scratchpad.
  A2  delphi_adb drag con holdms y via (1.38): la orden que recibe el dispositivo, sus negativas sin lanzar adb, y un
      Android cuyo input no tiene motionevent.

  De tests\python\test_informes_fable_130.py. }

interface

implementation

uses
  Bat.Maquina, System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba,
    Lsp.Texts;

{$TEXTBLOCK LF}

type
  TInformesFable130 = class(TPrueba)
  strict private
    BlancoDEInputText: string;
    DPR: string;
    Limpio: string;
    Lineas_: string;
    Proy: string;
    Sa: TCliente;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function LeeUno(const Ruta: string): string;
    function TraeNotaDelLote(const T: string): Boolean;
    procedure ConRutinas(N: Integer);
    function Compila(const Verbosidad: string; const Mas_: array of const): string;
    function De(const LasLineas: TJson; const Fichero: string): TArray<string>;
    procedure Pon_(const Ruta: string; const LasLineas: TArray<string>; const Cod: string);
    function LineasDe(const Ruta: string; const Cod: string): TArray<string>;
    function Cajas(const J: TJson): TArray<string>;
    function Adb(const Kw: array of const): string;
    function Ordenes: TArray<TArray<string>>;
    function LoQueEscribe(const Orden: string): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TInformesFable130.SitioDelExe: string;
begin
  Result := '';
end;

procedure TInformesFable130.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  Escribe(Ruta, ElTexto.Replace(#10, #13#10), Ansi);
end;

function TInformesFable130.LeeUno(const Ruta: string): string;
begin
  Exit(DeAnsi(Crudo(Ruta)));
end;

function TInformesFable130.TraeNotaDelLote(const T: string): Boolean;
begin
  // un trozo sin etiqueta: se reconoce por su formato
  Result := TRegEx.Match(IfThen(T <> '', T, ''), PatronDeFormato(SF_PATCH_OTRA_DE_ESTE_LOTE_FMT)).Success;
end;

procedure TInformesFable130.ConRutinas(N: Integer);
begin
  var Rutinas := string.Join('', CadaNumero(0, N - 1, function(I: Integer): string
    begin
      Result := Format('procedure P%d;'#13#10'var'#13#10'  X: Integer;'#13#10'begin'#13#10'  X := %d;'#13#10'end;'#13#10#13#10,
    [I, I]);
end));
  Escribe(DPR, StringReplace(Limpio, 'begin', Rutinas + 'begin', []), Ansi);
end;

function TInformesFable130.Compila(const Verbosidad: string; const Mas_: array of const): string;
begin
  var Args := Obj(['project', Proy, 'platform', 'Win64', 'config', 'Debug', 'verbosity', Verbosidad]);
  Anade(Args, Mas_);
  Result := Llama('delphi_build', Args, 240);
end;

function TInformesFable130.De(const LasLineas: TJson; const Fichero: string): TArray<string>;
begin
  Result := LosQue(LasLineas.Textos, function(const XLeido: string): Boolean
    begin
      Result := XLeido.Contains(Fichero + '(');
end);
end;

procedure TInformesFable130.Pon_(const Ruta: string; const LasLineas: TArray<string>; const Cod: string);
begin
  EscribeCrudo(Ruta, Codifica(string.Join(#13#10, LasLineas) + #13#10, Cod));
end;

function TInformesFable130.LineasDe(const Ruta: string; const Cod: string): TArray<string>;
begin
  Result := Copy(Descodifica(Crudo(Ruta), Cod).Split([#13#10]), 0, Length(Descodifica(Crudo(Ruta), Cod).Split([#13#10])) - 1);
end;

function TInformesFable130.Cajas(const J: TJson): TArray<string>;
begin
  Result := Ordena(J.TextosDe(['boxes', 'name']));
end;

function TInformesFable130.Adb(const Kw: array of const): string;
begin
  Result := Sa.Call('delphi_adb', Une(['device', 'FALSO1'], Kw), 60);
end;

function TInformesFable130.Ordenes: TArray<TArray<string>>;
begin
  Result := OrdenesDeAdb(Lineas_);
end;

{ Una orden troceada como la lee un sh: por los blancos y por ';' (que es un trozo suyo), con las comillas simples, las dobles y la barra que
  escapa. Lo que hace shlex en Python con punctuation_chars=';'. }
function TrozosDeSh(const AOrden: string): TArray<string>;
begin
  Result := nil;
  var Trozo := '';
  var Hay := False;
  var I := 1;
  while I <= Length(AOrden) do
  begin
    var C := AOrden[I];
    if C = '''' then
    begin
      Hay := True;
      Inc(I);
      while (I <= Length(AOrden)) and (AOrden[I] <> '''') do
      begin
        Trozo := Trozo + AOrden[I];
        Inc(I);
      end;
      Exige(I <= Length(AOrden), 'una comilla simple sin cerrar: ' + AOrden);
    end
    else if C = '"' then
    begin
      Hay := True;
      Inc(I);
      while (I <= Length(AOrden)) and (AOrden[I] <> '"') do
      begin
        if (AOrden[I] = '\') and (I < Length(AOrden)) and CharInSet(AOrden[I + 1], ['"', '\']) then
          Inc(I);
        Trozo := Trozo + AOrden[I];
        Inc(I);
      end;
      Exige(I <= Length(AOrden), 'una comilla doble sin cerrar: ' + AOrden);
    end
    else if C = '\' then
    begin
      Hay := True;
      Inc(I);
      Exige(I <= Length(AOrden), 'una barra al final: ' + AOrden);
      Trozo := Trozo + AOrden[I];
    end
    else if CharInSet(C, [' ', #9, #10, #13, ';']) then
    begin
      if Hay then
        Result := Result + [Trozo];
      Trozo := '';
      Hay := False;
      if C = ';' then
        Result := Result + [';'];
    end
    else
    begin
      Hay := True;
      Trozo := Trozo + C;
    end;
    Inc(I);
  end;
  if Hay then
    Result := Result + [Trozo];
end;

{ La orden del dispositivo de lo unico que recibio adb: '' si no fue una sola, con sus cuatro argumentos (-s, el, shell y ella). }
function LaDelDispositivo(const AOrdenes: TArray<TArray<string>>): string;
begin
  Result := '';
  if (Length(AOrdenes) = 1) and (Length(AOrdenes[0]) = 4) and Iguales(Copy(AOrdenes[0], 0, 3), ['-s', 'FALSO1', 'shell']) then
    Result := AOrdenes[0][3];
end;

{ Lo que escribiria en el campo la orden del dispositivo: su sh (shlex, POSIX) parte las ordenes por ';' y quita las comillas; input text cambia su %s por un blanco (medido en la tablet); Enter y Tab, las teclas. }
function TInformesFable130.LoQueEscribe(const Orden: string): string;
begin
  var ElTexto: string := '';
  var Cmd: TArray<string> := nil;
  for var Tok in TrozosDeSh(Orden) + [';'] do
  begin
    if Tok <> ';' then
    begin
      Cmd := Cmd + [Tok];
      Continue;
    end;
    if Iguales(Copy(Cmd, 0, 2), ['input', 'text']) then
      ElTexto := ElTexto + Cmd[2].Replace(BlancoDEInputText, ' ')
    else if Iguales(Cmd, ['input', 'keyevent', 'KEYCODE_ENTER']) then
      ElTexto := ElTexto + #10
    else if Iguales(Cmd, ['input', 'keyevent', 'KEYCODE_TAB']) then
      ElTexto := ElTexto + #9;
    Cmd := nil;
  end;
  Result := ElTexto;
end;

procedure TInformesFable130.Mide;
begin
  var Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 120, '', '', 'fable-130');
  // H1 y F1: delphi_build
  var Pdir := Raiz + '\pistas';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pistas', 'dir', Pdir]);
  DPR := Pdir + '\Pistas.dpr';
  Proy := Pdir + '\Pistas.dproj';
  var Otra := Pdir + '\UOtra.pas';
  var OtraBien := '''
    unit UOtra;

    interface

    function Calcula: Integer;
    procedure Q1;

    implementation

    function Calcula: Integer;
    var
      N: Integer;
    begin
      Result := N;
    end;

    procedure Q1;
    var
      X: Integer;
    begin
      X := 1;
    end;

    end.

    ''';
  Guarda(Otra, OtraBien);
  var T := Llama('delphi_config', ['command', 'add-unit', 'project', Proy, 'path', Otra]);
  Check('preparacion: UOtra en el proyecto', not Fallo(T), Copy(T, 1, 200));
  Limpio := LeeUno(DPR);
  // H1 - mas de 50 hints
  ConRutinas(60);
  var J := TJson.De(Compila('normal', []));
  var H := J['hints'];
  var Ajenas := DeLaMaquina(H);
  Check('H1 su tope y la cuenta de todos (como antes)', (Length(H.Lista) = 50) and (J['hintsTotal'].Num = 61 + Ajenas),
    Dice([Length(H.Lista), J['hintsTotal'].Txt]));
  var Nota := IfThen(J['hintsNote'].Algo, J['hintsNote'].Txt, '');
  Check('H1 ...y la nota de como verlos todos: cuantos de cuantos, out= y files=', Abre(Nota, SN_BUILD_HINTS_CORTADOS_FMT) and
    Nota.Contains(Format('50 of %d', [61 + Ajenas])) and Nota.Contains('out=') and Nota.Contains('files='), Nota);
  ConRutinas(3);
  J := TJson.De(Compila('normal', []));
  Check('H1 control: sin corte, ni hintsTotal ni la nota', J['success'].Si and not J.Trae('hintsTotal') and
    not J.Trae('hintsNote') and (Length(J['hints'].Lista) = 4 + Ajenas), Copy(J.Txt, 1, 300));
  // F1 - files=
  var TodosH := J['hints'];
  var TodosW := J['warnings'];
  Check('F1 control sin files=: hints de los dos ficheros, el warning de UOtra, sin filesNote',
    (Length(De(TodosH, 'Pistas.dpr')) = 3) and (Length(De(TodosH, 'UOtra.pas')) = 1) and
    (Length(De(TodosW, 'UOtra.pas')) = 1) and not J.Trae('filesNote'), Copy(J.Txt, 1, 400));
  J := TJson.De(Compila('normal', ['files', 'UOtra.pas']));
  H := J['hints'];
  var WLeido := J['warnings'];
  Check('F1 files=UOtra.pas: solo los de UOtra', J['success'].Si and (Length(H.Lista) = 1) and
    Iguales(H.Textos, De(H, 'UOtra.pas')) and (Length(WLeido.Lista) = 1) and Iguales(WLeido.Textos, De(WLeido, 'UOtra.pas')),
    Copy(J.Txt, 1, 400));
  var Fn := IfThen(J['filesNote'].Algo, J['filesNote'].Txt, '');
  Check('F1 ...y la nota cuenta lo de otros ficheros (0 warnings, 3 hints)', Abre(Fn, SN_BUILD_SOLO_FICHEROS_FMT) and
    Fn.Contains('UOtra.pas') and Fn.Contains(Format('0 warnings and %d hints', [3 + Ajenas])), Fn);
  Check('F1 ...y lo dejado fuera no se cuela por la cola', not J['outputTail'].Trae('H2077'),
    Copy(IfThen(J['outputTail'].Algo, J['outputTail'].Txt, ''), 1, 300));
  J := TJson.De(Compila('normal', ['files', '*.dpr; nada*.pas']));
  H := J['hints'];
  WLeido := J['warnings'];
  Check('F1 varias mascaras, con comodin: los del .dpr', (Length(H.Lista) = 3) and Iguales(H.Textos, De(H, 'Pistas.dpr')) and
    WLeido.Vacia, Copy(J.Txt, 1, 400));
  J := TJson.De(Compila('quiet', ['files', 'UOtra.pas']));
  Check('F1 quiet + files=: los de ese fichero vienen (el log de avisos se escribe en quiet)', J['success'].Si and
    (Length(De(J['hints'], 'UOtra.pas')) = 1) and (Length(De(J['warnings'], 'UOtra.pas')) = 1), Copy(J.Txt, 1, 400));
  J := TJson.De(Compila('quiet', []));
  Check('F1 quiet sin files=: como antes, ni warnings ni hints', J['success'].Si and not J.Trae('hints') and
    not J.Trae('warnings'), Copy(J.Txt, 1, 300));
  T := Compila('normal', ['files', '..\UOtra.pas']);
  Check('F1 una mascara con carpeta: WS-005, que nombra files, y no se compila',
    Abre(T, SR_WS_PATTERN_DEBE_SER_MASCARA_FMT) and T.TrimLeft.StartsWith('[WS-005 INVALID_PARAM] files ') and
    not T.Contains('"success"'), Copy(T, 1, 200));
  T := Compila('normal', ['files', '*.{pas,dpr}']);
  Check('F1 llaves: WS-006, que nombra files', Abre(T, SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT) and
    Copy(T, 1, 60).Contains(' files '), Copy(T, 1, 200));
  Guarda(Otra, OtraBien.Replace('  X := 1;', '  X := NoExiste;'));
  J := TJson.De(Compila('normal', ['files', 'Pistas.dpr']));
  Check('F1 los errores van enteros: el de UOtra con files=Pistas.dpr', J['success'].No and
    (Length(De(J['errors'], 'UOtra.pas')) >= 1), Copy(J.Txt, 1, 400));
  Guarda(Otra, OtraBien);
  T := Llama('delphi_help', ['command', 'tool', 'name', 'delphi_build']);
  Check('F1 el contrato lo dice: files, a cualquier verbosidad, los errores enteros', T.Contains('"files"') and
    T.Contains('any verbosity') and T.Contains('errors always'), Copy(T, 1, 200));
  // E1: delphi_edit edits
  var UB := Raiz + '\edit\UBat.pas';
  var Orig := '''
    unit UBat;

    interface

    implementation

    procedure A;
    begin
      Uno;
    end;

    procedure B;
    begin
      Dos;
      Tres;
    end;

    end.

    ''';
  Guarda(UB, Orig);
  T := Llama('delphi_edit', ['path', UB, 'edits',
    Lista([Obj(['old', '  Uno;', 'new', '  Dos;'#10'  Tres;']), Obj(['old', '  Dos;'#10'  Tres;', 'new', '  Cuatro;'])])]);
  Check('E1 bloque: EDIT-015, como antes, y nada escrito', Es(T, SR_PATCH_BLOCK_AMBIGUOUS_FMT) and
    (LeeUno(UB) = Orig.Replace(#10, #13#10)), Copy(T, 1, 300));
  Check('E1 ...con la nota: en el fichero de antes esta UNA vez, en la linea 14, y como elegir', TraeNotaDelLote(T) and
    T.Contains('at line 14') and T.Contains('"occurrence": 1'), Copy(T, 1, 600));
  T := Llama('delphi_edit', ['path', UB, 'edits',
    Lista([Obj(['old', '  Uno;', 'new', '  Dos;'#10'  Tres;']),
    Obj(['old', '  Dos;'#10'  Tres;', 'new', '  Cuatro;', 'occurrence', 1])])]);
  Check('E1 ...y con occurrence 1 cae en la del original (la de B)', not Fallo(T) and (LeeUno(UB) = Orig.Replace('  Uno;', '  Dos;'#10'  Tres;').Replace('''
      Dos;
      Tres;
    end;

    end.
    ''', '''
      Cuatro;
    end;

    end.
    ''').Replace(#10, #13#10)), Dice([Copy(T, 1, 300), LeeUno(UB)]));
  Guarda(UB, Orig);
  T := Llama('delphi_edit', ['path', UB, 'edits',
    Lista([Obj(['old', '  Uno;', 'new', '  Dos;']), Obj(['old', '  Dos;', 'new', '  Cinco;'])])]);
  Check('E1 una linea: EDIT-077 con la misma nota (linea 14)', Es(T, SR_EDIT_ANCLA_NO_UNICA_FMT) and TraeNotaDelLote(T) and
    T.Contains('at line 14') and (LeeUno(UB) = Orig.Replace(#10, #13#10)), Copy(T, 1, 600));
  T := Llama('delphi_edit', ['path', UB, 'edits',
    Lista([Obj(['old', '  Uno;', 'new', '  Nuevo;']), Obj(['old', '  Nuevo;', 'new', '  Nuevo2;'])])]);
  Check('E1 lo que ya funcionaba: editar lo que escribio la entrada anterior', not Fallo(T) and
    LeeUno(UB).Contains('  Nuevo2;') and not LeeUno(UB).Contains('  Uno;'), Copy(T, 1, 300));
  Guarda(UB, Orig.Replace('  Uno;', '  Tres;'));
  T := Llama('delphi_edit', ['path', UB, 'edits',
    Lista([Obj(['old', '  Dos;', 'new', '  Dos2;']), Obj(['old', '  Tres;', 'new', '  Tres2;'])])]);
  Check('E1 lo que ya funcionaba: repetida en el fichero de antes, EDIT-130 y sin la nota nueva',
    Es(T, SR_PATCH_ANCLA_REPETIDA_FMT) and not TraeNotaDelLote(T), Copy(T, 1, 300));
  // M1: delphi_move
  var W := Raiz + '\mueve';
  Guarda(W + '\src\a.txt', 'A'#10);
  Guarda(W + '\src\sub\b.txt', 'B'#10);
  T := Llama('delphi_move', ['path', W + '\src', 'dest', W + '\dst']);
  Check('M1 carpeta a un dest que no existe: movida, entera', Abre(T, SK_MOVE_MOVIDO_FMT) and
    (LeeUno(W + '\dst\sub\b.txt') = 'B'#13#10) and not Existe(W + '\src'), Copy(T, 1, 300));
  Check('M1 ...sin copia en la papelera ni FILE-028', (Copias(W, 'src', CAJON_BORRADOS) = nil) and
    not Es(T, SN_FILE_COPIA_SEGURIDAD_EN_FMT), Dice([Copy(T, 1, 300), Junta(Copias(W, 'src', CAJON_BORRADOS))]));
  // el dirigido de Hermes (29-nov-2026): MOVE-013 no decia que no hay copia ni como deshacerlo
  Check('M1 ...y lo dice: un renombrado, sin copia, y se deshace moviendolo de vuelta (MOVE-028)',
    Es(T, SN_MOVE_RENOMBRADO_SIN_COPIA), Copy(T, 1, 300));
  T := Llama('delphi_move', ['path', W + '\dst\a.txt', 'dest', W + '\a2.txt']);
  Check('M1 un fichero: movido y sin copia', Abre(T, SK_MOVE_MOVIDO_FMT) and (LeeUno(W + '\a2.txt') = 'A'#13#10) and
    (Copias(W + '\dst', 'a.txt', CAJON_BORRADOS) = nil) and not Es(T, SN_FILE_COPIA_SEGURIDAD_EN_FMT), Copy(T, 1, 300));
  Guarda(W + '\src2\c.txt', 'C'#10);
  Guarda(W + '\dst\otro.txt', 'O'#10);
  T := Llama('delphi_move', ['path', W + '\src2', 'dest', W + '\dst']);
  var LasCopias := Copias(W, 'src2', CAJON_BORRADOS);
  Check('M1 lo que ya funcionaba: la mezcla en una carpeta que existe conserva su copia (FILE-028)',
    Abre(T, SK_MOVE_MOVIDO_FMT) and Es(T, SN_FILE_COPIA_SEGURIDAD_EN_FMT) and (Length(LasCopias) = 1) and
    (LeeUno(LasCopias[0] + '\c.txt') = 'C'#13#10) and (LeeUno(W + '\dst\c.txt') = 'C'#13#10),
    Dice([Copy(T, 1, 300), Junta(LasCopias)]));
  Check('M1 ...y una mezcla no lleva la nota del renombrado', not Es(T, SN_MOVE_RENOMBRADO_SIN_COPIA), Copy(T, 1, 300));
  T := Llama('delphi_help', ['command', 'tool', 'name', 'delphi_move']);
  Check('M1 el contrato lo dice', T.Contains('is a rename and takes no copy') and
    T.Contains('one into a folder that exists copies'), Copy(T, 1, 200));
  // F2: edits con from
  var MC := Raiz + '\mueve_codigo';
  CreaCarpeta(MC);
  var UA := MC + '\UA.pas';
  var UBF := MC + '\UB.pas';
  var UAL: TArray<string> := ['unit UA;', '', 'interface', '', 'implementation', '', 'procedure TOld.Uno;', 'begin',
    '  Writeln(''gestoría'');', 'end;', '', 'procedure TOld.Dos;', 'begin', 'end;', '', 'end.'];
  var UBL: TArray<string> := ['unit UB;', '', 'interface', '', 'implementation', '', 'end.'];
  Pon_(UA, UAL, 'cp1252');
  Pon_(UBF, UBL, 'utf-8-sig');
  T := Llama('delphi_edit', ['path', UBF, 'edits',
    Lista([Obj(['old', 'implementation', 'new', 'implementation'#10'{{from}}', 'from',
    Obj(['path', UA, 'fromline', 7, 'toline', 15]), 'replace', Lista([Lista(['TOld.', 'TNew.'])])])])]);
  var Esperado := Copy(UBL, 0, 5) + Cada(Tajada(UAL, 6, 15), function(L: string): string
    begin
      Result := L.Replace('TOld.', 'TNew.');
end) + Copy(UBL, 5, MaxInt);
  Check('F2 dos metodos de UA (CP1252) a UB (UTF-8): las lineas tal cual, con su acento y el replace', not Fallo(T) and
    (BytesDe(UBF) = #$EF#$BB#$BF + AUtf8(string.Join(#13#10, Esperado) + #13#10)),
    Dice([Copy(T, 1, 300), Copy(BytesDe(UBF), 1, 60), Junta(LineasDe(UBF, 'utf-8-sig'))]));
  Check('F2 ...la respuesta dice lo que tomo y cuantas sustituciones', Es(T, SN_PATCH_FROM_TOMADAS_FMT) and
    T.Contains('lines 7-15') and T.Contains('(9 lines)') and T.Contains('"TOld." with "TNew." 2 times'), Cola(T, 400));
  // (en vivo por produccion, 27-nov: delphi_edit es una tool de eco, su respuesta de exito no pasa por el filtro de salida, y
  // la nota daba la ruta con la letra real)
  Check('F2 ...y la ruta que nombra va con su unidad virtual, sin la letra real', (FugaDeLetra(T) = nil) and
    T.Contains(Virtual(UA)), Cola(T, 400));
  Check('F2 ...y el origen ni se toca', Iguales(LineasDe(UA, 'cp1252'), UAL), Junta(LineasDe(UA, 'cp1252')));
  T := Llama('delphi_edit', ['path', UA, 'edits',
    Lista([Obj(['old', 'procedure TOld.Uno;', 'new', '{{from}}'#10'procedure TOld.Uno;', 'from',
    Obj(['path', UA, 'fromline', 12, 'toline', 15])]),
    Obj(['old', 'procedure TOld.Dos;', 'occurrence', 1, 'toline', 15, 'delete', True])])]);
  Check('F2 un bloque movido dentro del mismo fichero, con su borrado, en UNA tanda (CP1252 sigue)', not Fallo(T) and
    Iguales(LineasDe(UA, 'cp1252'), Copy(UAL, 0, 6) + Tajada(UAL, 11, 15) + Tajada(UAL, 6, 11) + Copy(UAL, 15, MaxInt)),
    Dice([Copy(T, 1, 300), Junta(LineasDe(UA, 'cp1252'))]));
  Pon_(UA, UAL, 'cp1252');
  Pon_(UBF, UBL, 'utf-8-sig');
  var LosNombre1: TArray<string> := [SR_PATCH_FROM_RANGO_FMT, SR_PATCH_FROM_SIN_MARCA_FMT, SR_PATCH_FROM_REPLACE_NADA_FMT,
    SR_PATCH_FROM_NO_VA_FMT, SR_PATCH_FROM_REPLACE_FMT, SR_PATCH_FROM_FORMA_FMT];
  // ...y su nombre, para el titulo
  var Titulos: TArray<string> := ['SR_PATCH_FROM_RANGO_FMT', 'SR_PATCH_FROM_SIN_MARCA_FMT', 'SR_PATCH_FROM_REPLACE_NADA_FMT',
    'SR_PATCH_FROM_NO_VA_FMT', 'SR_PATCH_FROM_REPLACE_FMT', 'SR_PATCH_FROM_FORMA_FMT'];
  var LosEntrada1: TArray<TJson> := [Dic(['old', 'implementation', 'from', Obj(['path', UA, 'fromline', 10, 'toline', 99])]),
    Dic(['old', 'implementation', 'new', 'implementation', 'from', Obj(['path', UA, 'fromline', 7])]),
    Dic(['old', 'implementation', 'from', Obj(['path', UA, 'fromline', 7, 'toline', 8]), 'replace',
    Lista([Lista(['ZZZ', 'Y'])])]), Dic(['old', 'implementation', 'delete', True, 'from', Obj(['path', UA, 'fromline', 7])]),
    Dic(['old', 'implementation', 'new', 'x', 'replace', Lista([Lista(['a', 'b'])])]),
    Dic(['old', 'implementation', 'from', 'UA.pas:7-15'])];
  for var N1 := 0 to 5 do
  begin
    var Nombre := LosNombre1[N1];
    var Entrada := LosEntrada1[N1];
    T := Llama('delphi_edit', ['path', UBF, 'edits', Lista([Entrada.Copia])]);
    Check(Format('F2 %s, y nada escrito', [Titulos[N1]]), Es(T, Nombre) and Iguales(LineasDe(UBF, 'utf-8-sig'), UBL),
      Copy(T, 1, 200));
  end;
  var Fuera := Base + '\fuera.pas';
  Pon_(Fuera, UAL, 'cp1252');
  T := Llama('delphi_edit', ['path', UBF, 'edits',
    Lista([Obj(['old', 'implementation', 'from', Obj(['path', Fuera, 'fromline', 1])])])]);
  Check('F2 from de un fichero fuera de la jaula: la puerta de leer lo niega, nada escrito', Rechazado(T) and
    Iguales(LineasDe(UBF, 'utf-8-sig'), UBL), Copy(T, 1, 200));
  T := Llama('delphi_edit', ['path', UBF, 'edits',
    Lista([Obj(['old', 'implementation', 'new', 'implementation'#10'{{from}}', 'from',
    Obj(['path', UA, 'fromline', 10, 'toline', 11])])])]);
  Check('F2 la linea en blanco final de lo tomado se queda', not Fallo(T) and
    Iguales(LineasDe(UBF, 'utf-8-sig'), Copy(UBL, 0, 5) + ['end;', ''] + Copy(UBL, 5, MaxInt)),
    Junta(LineasDe(UBF, 'utf-8-sig')));
  var MD1 := MC + '\a.md';
  var MD2 := MC + '\b.md';
  Pon_(MD1, ['# A', 'uno', 'dos'], 'utf-8');
  Pon_(MD2, ['# B', 'fin'], 'utf-8');
  T := Llama('delphi_textedit', ['path', MD2, 'edits',
    Lista([Obj(['old', '# B', 'new', '# B'#10'{{from}}', 'from', Obj(['path', MD1, 'fromline', 2, 'toline', 3])])])]);
  Check('F2 delphi_textedit tambien (el mismo lote)', not Fallo(T) and
    Iguales(LineasDe(MD2, 'utf-8'), ['# B', 'uno', 'dos', 'fin']), Dice([Copy(T, 1, 200), Junta(LineasDe(MD2, 'utf-8'))]));
  for var Tool in ['delphi_edit', 'delphi_textedit'] do
  begin
    T := Llama('delphi_help', ['command', 'tool', 'name', Tool]);
    Check(Format('F2 el contrato de %s lo dice: from, {{from}} y replace', [Tool]), T.Contains('\"from\"') and
      T.Contains('{{from}}') and T.Contains('\"replace\"'), Copy(T, 1, 200));
  end;
  // L1: layout component=
  var LD := Raiz + '\layout';
  CreaCarpeta(LD);
  var DFM := LD + '\ULay.dfm';
  var Bloque := '''
      object Panel%d: TPanel
        Left = %d
        Top = 0
        Width = 200
        Height = 100
        object Button%d: TButton
          Left = 10
          Top = 10
          Width = 0
          Height = 25
        end
      end

    ''';
  Guarda(DFM, '''
    object Form1: TForm1
      Left = 0
      Top = 0
      ClientHeight = 300
      ClientWidth = 400

    ''' + Format(Bloque, [1, 0, 1]) + Format(Bloque, [2, 200, 2]) + 'end'#10);
  Guarda(LD + '\ULay.pas', '''
    unit ULay;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

    type
      TForm1 = class(TForm)
        Panel1: TPanel;
        Button1: TButton;
        Panel2: TPanel;
        Button2: TButton;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  J := TJson.De(Llama('delphi_designer', ['command', 'layout', 'path', DFM], 120));
  Check('L1 control: sin component, las cajas y lo juzgado de los dos paneles',
    (Menos(['Panel1', 'Button1', 'Panel2', 'Button2'], Menos(Cajas(J), nil)) = nil) and
    Alguno(J['zeroSize'].Textos, function(const Z: string): Boolean
    begin
      Result := Z.Contains('Button1');
end) and Alguno(J['zeroSize'].Textos, function(const Z: string): Boolean
    begin
      Result := Z.Contains('Button2');
end), Copy(J.Txt, 1, 400));
  J := TJson.De(Llama('delphi_designer', ['command', 'layout', 'path', DFM, 'component', 'Panel1'], 120));
  var Zs := J['zeroSize'];
  Check('L1 component=Panel1: solo Panel1 y lo suyo', Iguales(Cajas(J), ['Button1', 'Panel1']), Copy(J.Txt, 1, 400));
  Check('L1 ...y de lo juzgado, lo que los nombra (Button1, no Button2); clean de lo que queda',
    Alguno(Zs.Textos, function(const Z: string): Boolean
    begin
      Result := Z.Contains('Button1');
end) and not Alguno(Zs.Textos, function(const Z: string): Boolean
    begin
      Result := Z.Contains('Button2');
end) and J['clean'].No, Zs.Txt);
  Check('L1 ...y lo dice', (J['component'].Txt = 'Panel1') and Abre(J['componentNote'].Txt, SN_DESIGNER_LAYOUT_COMPONENTE_FMT),
    Copy(J.Txt, 1, 300));
  T := Llama('delphi_designer', ['command', 'layout', 'path', DFM, 'component', 'NoEsta'], 120);
  Check('L1 un componente que el form no tiene: la negativa de get, sin layout', Rechazado(T) and not T.Contains('"boxes"'),
    Copy(T, 1, 200));
  // L1b (S8 de la revision del preview, 7-dic-2026): lo juzgado se filtra por los nombres que da quien lo escribe, no con una
  // regex sobre su texto: un TShape que se llama Line casaba con el "line N" de cualquier aviso, y layout component=Line se
  // quedaba con el Button2 de lado cero de otro panel
  var Dfm2 := LD + '\ULine.dfm';
  Guarda(Dfm2, '''
    object Form2: TForm2
      Left = 0
      Top = 0
      ClientHeight = 300
      ClientWidth = 400
      object Line: TShape
        Left = 0
        Top = 200
        Width = 400
        Height = 2
      end

    ''' + Format(Bloque, [2, 200, 2]) + 'end'#10);
  Guarda(LD + '\ULine.pas', '''
    unit ULine;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

    type
      TForm2 = class(TForm)
        Line: TShape;
        Panel2: TPanel;
        Button2: TButton;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  J := TJson.De(Llama('delphi_designer', ['command', 'layout', 'path', Dfm2], 120));
  Check('L1b control: sin component, el lado cero de Button2, con su "line N"',
    Alguno(J['zeroSize'].Textos, function(const Z: string): Boolean
    begin
      Result := Z.Contains('Button2') and Z.Contains('line');
end), Copy(J.Txt, 1, 400));
  J := TJson.De(Llama('delphi_designer', ['command', 'layout', 'path', Dfm2, 'component', 'Line'], 120));
  Check('L1b component=Line: su caja, y de lo juzgado nada de Button2 (su aviso dice "line N", no nombra a Line). ROJO ' +
      'contra e109b1cd', Iguales(Cajas(J), ['Line']) and not Alguno(J['zeroSize'].Textos, function(const Z: string): Boolean
    begin
      Result := Z.Contains('Button2');
end) and J['clean'].Si, Copy(J.Txt, 1, 500));
  // D1: delphi_list sizes / hash
  var TAM := Raiz + '\tam';
  var Filas2: TArray<TArray<string>> := [
    ['a\f1.txt', 'abc'],
    ['a\f2.txt', 'abc'],
    ['a\g.txt', 'abcd'],
    ['a\Win64\Debug\x.dcu', StringOfChar('x', 100)],
    ['b\h.txt', 'z']];
  for var Fila in Filas2 do
  begin
    var Rel := Fila[0];
    var Datos := Fila[1];
    CreaCarpeta(ExtractFileDir(TAM + '\' + Rel));
    EscribeCrudo(TAM + '\' + Rel, Datos);
  end;
  J := TJson.De(Llama('delphi_list', ['root', TAM, 'dirs', True, 'sizes', True]));
  var Ds := PorClave(Dentro(J['folders'].Lista, 'dirs'), 'name');
  var A := Ds['a'];
  var B := Ds['b'];
  Check('D1 sizes: cada subcarpeta con sus ficheros y bytes, TODO lo de dentro', (A['files'].Num = 4) and
    (A['bytes'].Num = 110) and (B['files'].Num = 1) and (B['bytes'].Num = 1), Copy(J.Txt, 1, 400));
  Check('D1 ...lo que un listado esconde (lo compilado), aparte, y la fecha del mas reciente', (A['hiddenFiles'].Num = 1) and
    (A['hiddenBytes'].Num = 100) and not B.Trae('hiddenFiles') and A['modified'].Algo, A.Txt);
  Check('D1 ...y la nota de que cuenta cada cifra', Abre(J['sizesNote'].Txt, SN_LIST_SIZES), Copy(J.Txt, 1, 300));
  J := TJson.De(Llama('delphi_list', ['root', TAM + '\a', 'pattern', '*.txt', 'hash', True]));
  var Sh := PorClave(Dentro(J['folders'].Lista, 'files'), 'name', 'sha256');
  Check('D1 hash: el sha256 de cada fichero, el mismo para dos iguales',
    (Sh['f1.txt'].Txt.ToLower = Sh['f2.txt'].Txt.ToLower) and (Sh['f2.txt'].Txt.ToLower = Sha256De('abc')), Sh.Txt);
  Check('D1 ...y el distinto, distinto', not MatchStr(Sh['g.txt'].Txt, ['', Sh['f1.txt'].Txt]), Sh.Txt);
  T := Llama('delphi_list', ['root', TAM, 'sizes', True]);
  Check('D1 sizes sin dirs=true: no va con ese modo (LIST-015)', Abre(T, SR_LIST_NO_VA_CON_MODO_FMT), Copy(T, 1, 200));
  T := Llama('delphi_list', ['root', TAM, 'dirs', True, 'hash', True]);
  Check('D1 hash con dirs=true: no va con ese modo (LIST-015)', Abre(T, SR_LIST_NO_VA_CON_MODO_FMT), Copy(T, 1, 200));
  // B50: la carpeta equivalente
  var IDE := RaizDelIde(Srv);
  if IDE = '' then
    Writeln('NOTA: B50 no se mide: sin instalacion activa')
  else
  begin
    // las tres ultimas carpetas de la instalacion
    var LaCola := ExcludeTrailingPathDelimiter(IDE).Split(['\']);
    LaCola := Copy(LaCola, Length(LaCola) - 3);
    Otra := 'C:\NoExisteEnEstaMaquina\' + string.Join('\', LaCola);
    var BP := Raiz + '\b50';
    Llama('delphi_create', ['kind', 'project-console', 'name', 'B50', 'dir', BP]);
    var PB := BP + '\B50.dproj';
    T := Llama('delphi_config', ['command', 'set-property', 'project', PB, 'name', 'DCC_UnitSearchPath', 'value', Otra]);
    Check('B50 fixture: el search path de otra maquina puesto', not Fallo(T), Copy(T, 1, 200));
    T := Llama('delphi_build', ['project', PB, 'platform', 'Win64', 'config', 'Debug'], 240);
    Check('B50 BUILD-050, y nombra la carpeta de la biblioteca de aqui que acaba igual (la instalacion)',
      Es(T, SR_BUILD_LECTURA_FUERA_FMT) and T.Contains('ends the same') and
      (EnDos(T, 'ends the same')[High(EnDos(T, 'ends the same'))]).Contains(string.Join('\', LaCola)), Copy(T, 1, 600));
  end;
  // R20: RUN-020 dice lo que si llega
  var Ad20 := AppdataPerfil(Base + '\r20', 'nada', '192.0.2.12');
  var LosRemotos3: TArray<string> := ['192.0.2.12', '192.0.2.99'];
  var LosDijo3: TArray<Boolean> := [True, False];
  for var N3 := 0 to 1 do
  begin
    var Remotos := LosRemotos3[N3];
    var Dijo := LosDijo3[N3];
    var S20: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Raiz, 'APPDATA=' + Ad20, 'DELPHI_MCP_REMOTE_HOSTS=' + Remotos,
      'DELPHI_MCP_ALLOW_REMOTE_RUN=1', 'DELPHI_MCP_PACLIENT=' + PaclientFalso], 120, '', '', 'fable-130-r20');
    T := S20.Call('delphi_desktop', ['command', 'status', 'profile', 'nada'], 120);
    Cierra(S20);
    if Dijo then
      Check('R20 RemoteHosts nombra el host: RUN-020 dice que deploy y remote-run llegan',
        Abre(T, SR_DESKTOP_HOST_DENIED_FMT) and T.Contains('may still reach'), Copy(T, 1, 400))
    else
    begin
      // (medido: sin el host en RemoteHosts contesta PAS-033 ANTES, y RUN-020 no llega a salir; la pregunta del servidor queda
      // de segunda barrera)
      Check('R20 RemoteHosts no lo nombra: PAS-033 contesta antes, sin RUN-020 ni la nota',
        Abre(T, SR_PASERVER_HOST_DENIED_FMT) and not T.Contains('may still reach'), Copy(T, 1, 400));
    end;
  end;
  // A1: delphi_adb
  var ADBIN := DeMentira(Srv, Raiz + '\stubs', 'AdbApunta', '''
      var Aqui := ExtractFilePath(ParamStr(0));
      var A: TArray<string> := [];
      for var I := 1 to ParamCount do
        A := A + [ParamStr(I)];
      if (Length(A) >= 1) and (A[0] = 'start-server') then
        Exit;
      TFile.AppendAllText(TPath.Combine(Aqui, 'lineas.txt'), string(GetCommandLine) + #13#10, TEncoding.UTF8);
      var Mudo := TFile.Exists(TPath.Combine(Aqui, 'mudo'));
      if (Length(A) >= 2) and (A[0] = '-s') then
        A := Copy(A, 2, MaxInt);
      if (Length(A) >= 1) and (A[0] = 'get-state') then
      begin
        if Mudo then Writeln('offline') else Writeln('device');
      end

    ''' + RamaDeLaCaptura('40x20') + '''
      else if TFile.Exists(TPath.Combine(Aqui, 'viejo')) and string(GetCommandLine).Contains('motionevent') then
        Writeln('Error: Unknown command: motionevent')
      else if Mudo then
        Halt(255);

    ''');
  // el adb que nombra el SDK va FUERA de la jaula: uno en una carpeta que la sesion escribe no se lanza (ADB-035)
  var ADB_2 := OtraCarpeta('informes-fable-130' + '-fuera') + '\AdbApunta.exe';
  CopiaFichero(ADBIN, ADB_2);
  Lineas_ := ExtractFileDir(ADB_2) + '\lineas.txt';
  var Mudo := ExtractFileDir(ADB_2) + '\mudo';
  // el input de un Android sin motionevent: lo dice y sale con 0
  var Viejo := ExtractFileDir(ADB_2) + '\viejo';
  EscribeCrudo(ExtractFileDir(ADB_2) + '\base.png', UnPng(40, 20));
  var Appd := AppdataPerfil(Base + '\adb-ad', 'mcp-fable-130', '127.0.0.1');
  ApuntaAdb(Appd, ADB_2);
  Sa := Arranca(['DELPHI_MCP_ROOTS=' + Raiz, 'APPDATA=' + Appd, 'DELPHI_MCP_ADB_DEVICES=FALSO1'], 120, '', '', 'fable-130-adb');
  // lo que input text lee como un blanco (medido en la tablet: 'hola%smundo' escribio 'hola mundo'); no es un formato del
  // catalogo del servidor
  BlancoDEInputText := '%s';
  Ordenes;
  T := Adb(['command', 'double-tap', 'x', 10, 'y', 5]);
  var O := Ordenes;
  Check('A1 double-tap: los dos tap en UNA orden del dispositivo, un argumento de adb', Abre(T, SK_ADB_DOBLE_TOQUE_FMT) and
    (LaDelDispositivo(O) = 'input tap 10 5; input tap 10 5'), Dice([Copy(T, 1, 200), Dichas(O)]));
  T := Adb(['command', 'drag', 'x', 1, 'y', 2, 'tox', 30, 'toy', 15]);
  O := Ordenes;
  Check('A1 drag: input swipe con su duracion', Abre(T, SK_ADB_ARRASTRE_FMT) and
    (LaDelDispositivo(O) = 'input swipe 1 2 30 15 500'), Dice([Copy(T, 1, 200), Dichas(O)]));
  var Texto_ := 'a''b"c & $HOME `id` $(id) %s 50% x\y\'#10'l2'#9'fin';
  T := Adb(['command', 'type', 'text', Texto_, 'x', 3, 'y', 4]);
  O := Ordenes;
  Check('A1 type: un argumento de adb, que empieza pulsando en x,y', Abre(T, SK_ADB_ESCRITO_EN_FMT) and LaDelDispositivo(O).StartsWith('input tap 3 4; '), Dice([Copy(T, 1, 200), Dichas(O)]));
  Check('A1 ...y lo que escribiria el dispositivo es el texto pedido, tal cual', (O <> nil) and
    (LoQueEscribe(LaDelDispositivo(O)) = Texto_), Dice([Dichas(O), LoQueEscribe(LaDelDispositivo(O))]));
  T := Adb(['command', 'type', 'text', 'niño']);
  Check('A1 type con una letra no ASCII: ADB-039 por su nombre, y adb ni se lanza', Abre(T, SR_ADB_TEXTO_FMT) and
    T.Contains('U+00F1') and (Ordenes = nil), Copy(T, 1, 200));
  T := Adb(['command', 'type']);
  Check('A1 type sin text: ADB-044', Abre(T, SR_ADB_NEED_TEXT), Copy(T, 1, 200));
  T := Adb(['command', 'drag', 'x', 1, 'y', 2]);
  Check('A1 drag sin tox/toy: ADB-043', Abre(T, SR_ADB_DRAG_NEED_TO), Copy(T, 1, 200));
  // A2 de la 1.36 (1.38): holdms, lo quieto tras apretar, y via, los puntos por los que pasa sin soltar. Medido en vivo en la
  // Tab S6 Lite el 24-dic-2026: input swipe no da pulsacion larga, y una app no lo toma por arrastre
  T := Adb(['command', 'drag', 'x', 1, 'y', 2, 'tox', 31, 'toy', 12, 'holdms', 600]);
  O := Ordenes;
  var Partes: TArray<string>;
  Partes := LaDelDispositivo(O).Split(['; ']);
  Check('A2 drag holdms=600: aprieta, espera 0.600 s, se mueve en pasos hasta tox,toy y suelta, en UNA orden',
    Abre(T, SK_ADB_ARRASTRE_FMT) and Iguales(Copy(Partes, 0, 2), ['input motionevent DOWN 1 2', 'sleep 0.600']) and
    Iguales(Copy(Partes, 2), ['input motionevent MOVE 7 4', 'input motionevent MOVE 13 6', 'input motionevent MOVE 19 8',
    'input motionevent MOVE 25 10', 'input motionevent MOVE 31 12', 'input motionevent UP 31 12']), Dice([Copy(T, 1, 200), Dichas(O)]));
  T := Adb(['command', 'drag', 'x', 1, 'y', 2, 'tox', 5, 'toy', 6, 'via', '10,15; 30,2']);
  O := Ordenes;
  Partes := LaDelDispositivo(O).Split(['; ']);
  var Sitios: TArray<string> := nil;
  var Aprietos := '';
  for var Parte in Partes do
    if Parte.Contains(' MOVE ') then
      Sitios := Sitios + [Parte.Substring(Parte.IndexOf(' MOVE ') + 6)]
    else if Parte.Contains(' UP ') or Parte.Contains(' DOWN ') then
      Aprietos := Aprietos + Parte + ';';
  Check('A2 drag via: pasa por cada punto en su orden, sin soltar hasta el final, y sin espera',
    Abre(T, SK_ADB_ARRASTRE_FMT) and T.Contains('(10,15) (30,2)') and not Junta(Partes).Contains('sleep') and
    (Length(Sitios) = 15) and (Sitios[4] = '10 15') and (Sitios[9] = '30 2') and (Sitios[14] = '5 6') and
    (Aprietos = 'input motionevent DOWN 1 2;input motionevent UP 5 6;'), Dice([Copy(T, 1, 200), Dichas(O)]));
  T := Adb(['command', 'drag', 'x', 10, 'y', 5, 'tox', 1, 'toy', 1, 'via', '5,5', 'holdms', 1500, 'frame', '20x10@40x20+0+0']);
  O := Ordenes;
  Check('A2 ...y con frame, via es de esa imagen, como x,y', LaDelDispositivo(O).Contains('DOWN 20 10; sleep 1.500') and LaDelDispositivo(O).Contains('MOVE 10 10') and
    LaDelDispositivo(O).EndsWith('UP 2 2'), Dice([Copy(T, 1, 200), Dichas(O)]));
  for var Via in ['1,2,3', '1', 'a,b', '1,2;;3,4', '-1,2', DupeString('1,1;', 10) + '1,1'] do
  begin
    T := Adb(['command', 'drag', 'x', 1, 'y', 2, 'tox', 5, 'toy', 6, 'via', Via]);
    Check(Format('A2 via=%s: CAPT-020, y adb ni se lanza', [Copy(Via, 1, 12)]), Abre(T, SR_CAPTURE_VIA_FMT) and
      (Ordenes = nil), Copy(T, 1, 200));
  end;
  T := Adb(['command', 'drag', 'x', 1, 'y', 2, 'tox', 5, 'toy', 6, 'holdms', 5001]);
  Check('A2 holdms por encima del tope: CAPT-021, y adb ni se lanza', Abre(T, SR_CAPTURE_HOLDMS_FMT) and (Ordenes = nil),
    Copy(T, 1, 200));
  T := Adb(['command', 'drag', 'x', 1, 'y', 2, 'tox', 5, 'toy', 6, 'via', '1,1', 'frame', '4x4@40x20+0+0']);
  Check('A2 un punto fuera de la imagen de su frame: CAPT-005', Abre(T, SR_CAPTURE_FRAME_OUT_FMT) and (Ordenes = nil),
    Copy(T, 1, 200));
  T := Adb(['command', 'tap', 'x', 1, 'y', 2, 'holdms', 600]);
  Check('A2 holdms con tap: no va con el (ADB-028)', Abre(T, SR_ADB_NO_VA_CON_COMANDO_FMT) and (Ordenes = nil),
    Copy(T, 1, 200));
  EscribeCrudo(Viejo, '');
  T := Adb(['command', 'drag', 'x', 1, 'y', 2, 'tox', 5, 'toy', 6, 'holdms', 600]);
  Check('A2 un Android sin motionevent: ADB-049, que dice que sin ellos si', Abre(T, SR_ADB_SIN_MOTIONEVENT), Copy(T, 1, 300));
  T := Adb(['command', 'drag', 'x', 1, 'y', 2, 'tox', 5, 'toy', 6]);
  Check('A2 ...y ahi el drag de siempre sigue', Abre(T, SK_ADB_ARRASTRE_FMT), Copy(T, 1, 300));
  Borra(Viejo);
  Ordenes;
  T := Adb(['command', 'double-tap', 'tox', 3, 'toy', 3, 'x', 1, 'y', 1]);
  Check('A1 tox con double-tap: no va con el (ADB-028)', Abre(T, SR_ADB_NO_VA_CON_COMANDO_FMT), Copy(T, 1, 200));
  J := TJson.De(Adb(['command', 'screenshot', 'region', '10,5,20,10']));
  Check('A1 screenshot region=: el recorte, con su origen, su region y la pantalla entera',
    MismoJson(J['origin'], Dic(['x', 10, 'y', 5])) and (J['region'].Txt = '10,5,20,10') and (J['croppedFrom'].Txt = '40x20') and
    (J['image'].Txt = '40x20') and (J['frame'].Txt = '20x10@20x10+10+5'), Copy(J.Txt, 1, 400));
  Ordenes;
  T := Adb(['command', 'tap', 'x', 0, 'y', 0, 'frame', J['frame'].Copia]);
  O := Ordenes;
  Check('A1 ...y un tap medido sobre el recorte cae en la pantalla (10,5); tap, como siempre (lo que ya funcionaba)',
    (Length(O) = 1) and Iguales(O[0], ['-s', 'FALSO1', 'shell', 'input', 'tap', '10', '5']), Dice([Copy(T, 1, 200), Dichas(O)]));
  T := Adb(['command', 'screenshot', 'region', '1,2,3']);
  Check('A1 region mal escrita: ADB-040, antes de capturar', Abre(T, SR_ADB_REGION_BAD) and (Ordenes = nil), Copy(T, 1, 200));
  EscribeCrudo(Mudo, '');
  T := Adb(['command', 'double-tap', 'x', 1, 'y', 1]);
  Check('A1 adb falla sin decir nada: ADB-037, y lo que dice get-state justo despues (ADB-038)',
    Abre(T, SR_ADB_FALLO_SIN_TEXTO_FMT) and Es(T, SN_ADB_ESTADO_AHORA_FMT) and T.Contains('says: offline'), Copy(T, 1, 400));
  Borra(Mudo);
  T := Sa.Call('delphi_help', ['command', 'tool', 'name', 'delphi_adb']);
  // el CONTRATO, no la letra: "Plain ASCII only" (1.33, descripciones medidas) lo dice igual
  Check('A1 el contrato lo dice: los gestos, region y lo que type escribe', T.Contains('double-tap') and
    T.Contains('"tox"') and T.Contains('"text"') and T.Contains('"region"') and T.ToLower.Contains('plain ascii'),
    Copy(T, 1, 200));
end;

initialization
  Apunta('informes_fable_130', 'informes de Fable 1.30 battery', TInformesFable130);

end.
