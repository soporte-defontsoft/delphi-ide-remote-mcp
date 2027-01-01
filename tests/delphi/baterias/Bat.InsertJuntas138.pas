unit Bat.InsertJuntas138;

{ 1.38: un insert items= se juzga en UNA carga del form, no en tres por pieza. Informe de campo (22 y 23-dic-2026): una
  ficha FMX de 620 piezas, y con 240 ya puestas solo cabian 4 por llamada (217 piezas en 1.346 s; DSGN-254 con mas, sin
  escribir nada). Medido aqui en un .fmx de 240 piezas: 3 pasadas del ayudante por pieza, y la que pregunta a los editores
  del IDE pesa como las otras dos. Ahora 4 o 5 por tanda, tenga las piezas que tenga, y el resultado es el de los sueltos.

    T1 FMX, una ficha de 11 piezas - un contenedor nuevo con los suyos dentro, Align, textos, un TTabControl con dos
       pestanas, un TRectangle (sin tabulador) por medio y un TabOrder del agente -: 5 pasadas como mucho, y el .fmx y el
       .pas IGUALES, byte a byte, que los de los mismos insert sueltos (ROJO contra la 1.37: 3 por pieza). La primera
       version dejaba seleccionada la primera pestana y corria el tabulador: los de despues ya estaban dentro
    T2 VCL, en un form a 120 PPI: cada pieza nueva, tambien la de dentro de otra, con el tamano escalado del disenador, y
       los ficheros iguales que los de los sueltos (la primera version no escalaba la de dentro)
    T3 una que mueve a otros de FUERA de la tanda (un alTop junto a un alClient): en una carga, el vecino recolocado como
       con los sueltos, y la respuesta lo dice una vez, de la tanda (othersWritten)
    T4 con una no visual en la tanda: de una en una, como siempre, y el resultado el de los sueltos
    T5 los nombres que pone el IDE (sin component=), como los de los sueltos
    T6 una entrada negada en una tanda que iba junta: la negativa de siempre dice cual, y nada escrito
    Del revisor independiente de esto mismo (23-dic-2026), y de repetir sus casos:
    T7 VCL, las clases que NACEN alineadas (TToolBar, TStatusBar, TSplitter) entre las que reciben su Align: el splitter
       entre el arbol y las paginas, y las barras y el tabulador como con los sueltos (la primera version dejaba el
       splitter en el borde del form)
    T8 VCL, dos barras nuevas bajo un panel: el orden de los sueltos, que sale de su Top al entrar
    T9 VCL, dos paginas nuevas con algo anclado a la derecha en cada una: la que no se ve guarda tambien su DesignSize (con
       0,0, su contenido crece de mas al ejecutarse)
    T10 un evento en la tanda: sigue yendo junta (el ayudante dice cual no pudo poner y va en el texto); mandaba 60
       botones de uno en uno, y DSGN-254 no decia por que
    T11 un insert SUELTO de una clase que declaran dos unidades, con el uses en ramas: negado como siempre (USES-001), no
       un campo sin su unidad
    T12 (prueba de cliente con Haiku) cinco filas alineadas arriba o a la izquierda, sin dar su posicion: a la vista, en el
       orden en que se piden, sueltas y en tanda, en los dos marcos, tambien con un evento. Quedaban 1 5 4 3 2: cada una
       entraba en 10,10, delante de todas menos la primera (ROJO contra la 1.37). La que da su posicion va donde dice
    T17 (informe de campo, 26-dic-2026: 18 controles, dos veces DSGN-254) un form que YA tenia uno de una clase sin
       paquete: la tanda va junta, igual que los sueltos, y solo los hijos de SU padre llevan la nota de que no se sabe
       donde los deja el IDE (ROJO sin el arreglo: de una en una, 61 pasadas con aquellos 18, y sin decir por que)
    T18 lo de T17 con un evento y otro form en la carpeta: el ayudante dice que un evento no se pone sobre el form ya
       cargado, y no se relanza sin los vecinos (ROJO sin el arreglo: dos pasadas mas, que no podian servir)

  De tests\python\test_insert_juntas_138.py. }

interface

implementation

uses
  System.SysUtils, System.Math, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TInsertJuntas138 = class(TPrueba)
  strict private
    MAXPasadas: Integer;
    SRV_: string;
    function Insert(const Form: string; Kw: TJson): string;
    function Gemelos(const Nombre: string; const Kind: string; const Ext: string; const LaBase: TArray<TJson> = nil): TArray<string>;
    procedure LeeUno(out ASale1: string; out ASale2: string; const F: string);
    function LeeUnoTodo(const F: string): TArray<string>;
    function Pasadas: Integer;
    procedure Primera(out ASale1: TArray<string>; out ASale2: TArray<string>; const A: string; const B: string);
    function PrimeraTodo(const A: string; const B: string): TArray<string>;
    function SinExplicit(const B: string): string;
    function Compara(const Que: string; const Sueltos: string; const Tanda: string; const Items: TArray<TJson>; Juntas: Boolean = True; const Limpia: TFunc<string, string> = nil): string;
    function ALaVista(const Form: string; const Eje: string): TArray<string>;
    function Orden(const F: string): string;
    function Coleccion(const F: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TInsertJuntas138.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TInsertJuntas138.Insert(const Form: string; Kw: TJson): string;
begin
  Result := Llama('delphi_designer', Con(Kw, ['command', 'insert', 'path', Form]), 300);
end;

{ Dos proyectos iguales, con lo de BASE ya puesto: (form de los sueltos, form de la tanda). }
function TInsertJuntas138.Gemelos(const Nombre: string; const Kind: string; const Ext: string; const LaBase: TArray<TJson> = nil): TArray<string>;
begin
  var Fs: TArray<string> := nil;
  for var K in ['S', 'T'] do
  begin
    var D := Jaula + '\' + Nombre + K;
    Llama('delphi_create', ['kind', Kind, 'name', 'App', 'dir', D]);
    var F := D + '\' + 'UMain' + Ext;
    for var It in LaBase do
    begin
      var R := Insert(F, It);
      Check(Format('fixture: %s en %s', [It.Debe('component').Txt, Nombre + K]), not Fallo(R), Copy(R, 1, 200));
    end;
    Fs := Fs + [F];
  end;
  Result := Fs;
end;

procedure TInsertJuntas138.LeeUno(out ASale1: string; out ASale2: string; const F: string);
begin
  ASale1 := Crudo(F);
  ASale2 := Crudo(ChangeFileExt(F, '') + '.pas');
end;

function TInsertJuntas138.LeeUnoTodo(const F: string): TArray<string>;
begin
  var V1: string;
  var V2: string;
  LeeUno(V1, V2, F);
  Result := [V1, V2];
end;

function TInsertJuntas138.Pasadas: Integer;
begin
  Result := PasadasDelAyudante(SRV_);
end;

{ La primera linea distinta de dos ficheros, con las de alrededor. }
procedure TInsertJuntas138.Primera(out ASale1: TArray<string>; out ASale2: TArray<string>; const A: string; const B: string);
begin
  var A_2 := Lineas(A);
  var B_2 := Lineas(B);
  var I := 0;
  while (I < Min(Length(A_2), Length(B_2))) and (A_2[I] = B_2[I]) do
    Inc(I);
  ASale1 := Tajada(A_2, Max(0, I - 3), I + 3);
  ASale2 := Tajada(B_2, Max(0, I - 3), I + 3);
end;

function TInsertJuntas138.PrimeraTodo(const A: string; const B: string): TArray<string>;
begin
  var V1: TArray<string>;
  var V2: TArray<string>;
  Primera(V1, V2, A, B);
  Result := [Junta(V1), Junta(V2)];
end;

{ Sin las Explicit* de la VCL: los limites que tenia uno antes de alinearse, que cada carga recalcula. }
function TInsertJuntas138.SinExplicit(const B: string): string;
begin
  Result := TRegEx.Replace(B, '\r?\n *Explicit\w+ = [^\r\n]*', '');
end;

{ Los sueltos en SUELTOS y la tanda en TANDA: la respuesta de la tanda, y las dos comprobaciones de siempre. }
function TInsertJuntas138.Compara(const Que: string; const Sueltos: string; const Tanda: string; const Items: TArray<TJson>; Juntas: Boolean = True; const Limpia: TFunc<string, string> = nil): string;
var
  R: string;
begin
  for var It in Items do
  begin
    R := Insert(Sueltos, It);
    Check(Format('fixture: %s, suelto', [IfThen(It.Trae('component'), It['component'].Txt, It['classname'].Txt)]), not Fallo(R), Copy(R, 1, 200));
  end;
  var P0 := Pasadas;
  R := Insert(Tanda, Dic(['items', ListaJson(Items)]));
  var N := Pasadas - P0;
  if Juntas then
    Check(Format('%s: %d piezas en %d pasadas del ayudante como mucho (ROJO contra la 1.37: 3 por pieza)',
      [Que, Length(Items), MAXPasadas]), not Fallo(R) and (0 < N) and (N <= MAXPasadas), Dice([N, Copy(R, 1, 300)]))
  else
    Check(Format('%s: de una en una, como siempre (mas de %d pasadas)', [Que, MAXPasadas]), not Fallo(R) and (N > MAXPasadas),
      Dice([N, Copy(R, 1, 300)]));
  var A := LeeUnoTodo(Sueltos);
  var B := LeeUnoTodo(Tanda);
  if Assigned(Limpia) then
  begin
    A[0] := Limpia(A[0]);
    B[0] := Limpia(B[0]);
  end;
  Check(Format('%s: el form IGUAL que el de los sueltos%s', [Que, IfThen(Assigned(Limpia), '', ', byte a byte')]),
    A[0] = B[0], Junta(PrimeraTodo(A[0], B[0])));
  Check(Format('%s: ...y su .pas (los campos y las unidades, en su orden)', [Que]), A[1] = B[1],
    Dice([Length(A[1]), Length(B[1])]));
  Result := R;
end;

{ Las Fila*, en el orden en que quedan a la vista por ese eje. }
function TInsertJuntas138.ALaVista(const Form: string; const Eje: string): TArray<string>;
begin
  var Suyas: TArray<string> := nil;
  for var Caja in TJson.De(Llama('delphi_designer', ['command', 'layout', 'path', Form], 300))['boxes'].Lista do
    if Caja['name'].Txt.StartsWith('Fila') then
      Suyas := Suyas + [Format('%.6d %s', [Caja[Eje].Num + 1000, Caja['name'].Txt])];
  Result := Cada(Ordena(Suyas), function(X: string): string
begin
  Result := X.Substring(7);
end);
end;

{ El TabOrder escrito de cada uno: E1 E2 E3 B4. }
function TInsertJuntas138.Orden(const F: string): string;
begin
  var T := TextoUtf8(F);
  Result := '';
  for var N in ['E1', 'E2', 'E3', 'B4'] do
    Result := Result + N + '=' + TRegEx.Match(T, 'object ' + N +
      ': \w+\r?\n(?:(?!  object |  end\b).*\r?\n)*?\s*TabOrder = (\d+)').Groups[1].Value + ' ';
end;

function TInsertJuntas138.Coleccion(const F: string): TArray<string>;
begin
  var T := TextoUtf8(F);
  var M := TRegEx.Match(T, 'ControlCollection = <(.*?)>', [roSingleLine]);
  if M.Success then
    Result := Todas(M.Groups[1].Value, 'Control = (\w+)')
  else
    Result := nil;
end;

procedure TInsertJuntas138.Mide;
var
  O1: string;
  Ext: string;
  F: string;
  Kind: string;
  Lado: string;
  Marco: string;
  N: string;
  Quiere: TArray<string>;
begin
  SRV_ := Base + '\srv';
  Arranca([], 300);
  MAXPasadas := 5;
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  // T1
  var Par20 := Gemelos('Ficha', 'project-fmx', '.fmx', [Dic(['classname', 'TButton', 'component', 'Viejo'])]);
  var F1 := Par20[0];
  var F2 := Par20[1];
  var R := Compara('T1 FMX', F1, F2, [Dic(['classname', 'TRectangle', 'component', 'Ficha', 'props',
    'Position.X=20;Position.Y=60;Size.Width=320;Size.Height=240;Fill.Color=xFFF0F0F0']),
    Dic(['classname', 'TLayout', 'component', 'Cabecera', 'parent', 'Ficha', 'props', 'Align=Top;Size.Height=32']),
    Dic(['classname', 'TLabel', 'component', 'Titulo', 'parent', 'Cabecera', 'props', 'Align=Client;Text=''Titulo''']),
    Dic(['classname', 'TButton', 'component', 'Cerrar', 'parent', 'Cabecera', 'props', 'Align=Right;Text=''X''']),
    Dic(['classname', 'TTabControl', 'component', 'Hojas', 'parent', 'Ficha', 'props', 'Align=Client']),
    Dic(['classname', 'TTabItem', 'component', 'HojaUno', 'parent', 'Hojas', 'props', 'Text=''Uno''']),
    Dic(['classname', 'TTabItem', 'component', 'HojaDos', 'parent', 'Hojas', 'props', 'Text=''Dos''']),
    Dic(['classname', 'TEdit', 'component', 'Nombre', 'parent', 'HojaUno', 'props', 'Position.X=16;Position.Y=16']),
    Dic(['classname', 'TRectangle', 'component', 'Raya', 'props', 'Align=Bottom;Size.Height=4']),
    Dic(['classname', 'TEdit', 'component', 'Primero', 'props', 'TabOrder=0;Text=''p''']),
    Dic(['classname', 'TSwitch', 'component', 'Ultimo'])]);
  var T := SinMarca(DeUtf8(LeeUnoTodo(F2)[0]));
  var Dos := T.Substring(T.IndexOf('object HojaDos'));
  Check('T1 ...con la ultima pestana soltada seleccionada, como en el IDE',
    TRegEx.Match(Copy(Dos, 1, (if Dos.Contains(#10'    end') then Dos.IndexOf(#10'    end') else 900)),
    'IsSelected = True').Success, Copy(Dos, 1, 500));
  // T2
  var Par21 := Gemelos('Ppi', 'project-vcl', '.dfm');
  var V1 := Par21[0];
  var V2 := Par21[1];
  for F in [V1, V2] do
  begin
    var B := Crudo(F);
    N := TRegEx.Replace(B, 'PixelsPerInch = \d+', 'PixelsPerInch = 120');
    if not B.Contains('PixelsPerInch') then
      N := TRegEx.Create('(\r\n)(  TextHeight = \d+)').Replace(B, '$1  PixelsPerInch = 120$1$2', 1);
    EscribeCrudo(F, N);
  end;
  Check('fixture: los dos forms a 120 PPI', (LeeUnoTodo(V1)[0]).Contains('PixelsPerInch = 120') and
    (LeeUnoTodo(V2)[0]).Contains('PixelsPerInch = 120'));
  Compara('T2 VCL a 120 PPI', V1, V2, [Dic(['classname', 'TPanel', 'component', 'Panel', 'props',
    'Left=20;Top=30;Width=400;Height=200']), Dic(['classname', 'TBevel', 'component', 'Marco', 'parent', 'Panel', 'props',
    'Left=10;Top=10']), Dic(['classname', 'TButton', 'component', 'Aceptar', 'parent', 'Panel', 'props',
    'Caption=''Aceptar''']), Dic(['classname', 'TLabel', 'component', 'Rotulo', 'parent', 'Panel', 'props',
    'Left=30;Caption=''Rotulo''']), Dic(['classname', 'TEdit', 'component', 'Dato'])]);
  Check('T2 ...y el boton de dentro del panel nuevo, a la escala del form (94 de ancho, no 75)',
    TRegEx.Match(LeeUnoTodo(V2)[0], 'object Aceptar: TButton(?:(?!object ).)*?Width = 94', [roSingleLine]).Success,
    Cola(LeeUnoTodo(V2)[0], 900));
  // T3
  var Par22 := Gemelos('Vecino', 'project-vcl', '.dfm',
    [Dic(['classname', 'TMemo', 'component', 'Cuerpo', 'props', 'Align=alClient'])]);
  var W1 := Par22[0];
  var W2 := Par22[1];
  R := Compara('T3 una que mueve a otro de fuera', W1, W2,
    [Dic(['classname', 'TPanel', 'component', 'Arriba', 'props', 'Align=alTop;Height=41']),
    Dic(['classname', 'TButton', 'component', 'Buscar', 'parent', 'Arriba', 'props', 'Left=8;Top=8;Caption=''Buscar'''])]);
  var J := TJson.De(R);
  Check('T3 ...la respuesta lo dice UNA vez, de la tanda (othersWritten con Cuerpo)',
    Alguno(J['othersWritten'].Textos, function(const XLeido: string): Boolean
begin
  Result := XLeido.Contains('Cuerpo');
end) and not Alguno(J['items'].Textos, function(const XLeido: string): Boolean
begin
  Result := XLeido.Contains('othersWritten');
end), Copy(R, 1, 700));
  // T4
  var Par23 := Gemelos('NoVisual', 'project-vcl', '.dfm');
  var X1 := Par23[0];
  var X2 := Par23[1];
  Compara('T4 con una no visual', X1, X2, [Dic(['classname', 'TButton', 'component', 'Uno']),
    Dic(['classname', 'TTimer', 'component', 'Reloj']), Dic(['classname', 'TEdit', 'component', 'Dos'])], False);
  // T5
  var Par24 := Gemelos('SinNombre', 'project-fmx', '.fmx');
  var Y1 := Par24[0];
  var Y2 := Par24[1];
  R := Compara('T5 sin component=', Y1, Y2, [Dic(['classname', 'TButton']), Dic(['classname', 'TButton']),
    Dic(['classname', 'TLabel'])]);
  Check('T5 ...con los nombres del IDE', Iguales(TJson.De(R)['inserted'].Textos, ['Button1', 'Button2', 'Label1']),
    Copy(R, 1, 300));
  // T6
  var Antes := LeeUnoTodo(Y2);
  R := Insert(Y2, Dic(['items', Lista([Obj(['classname', 'TButton', 'component', 'Bueno']),
    Obj(['classname', 'TLabel', 'component', 'Malo', 'props', 'Align=NoExiste'])])]));
  Check('T6 una entrada negada: dice cual, y nada escrito', Es(R, SR_DESIGNER_ITEMS_ENTRADA_FMT) and
    R.Contains('entry 2 of 2') and Iguales(LeeUnoTodo(Y2), Antes), Copy(R, 1, 400));
  // T7, T8, T9
  var Par25 := Gemelos('Alineadas', 'project-vcl', '.dfm');
  var A1 := Par25[0];
  var A2 := Par25[1];
  Compara('T7 clases que nacen alineadas', A1, A2,
    [Dic(['classname', 'TToolBar', 'component', 'Barra']), Dic(['classname', 'TStatusBar', 'component', 'Estado']),
    Dic(['classname', 'TTreeView', 'component', 'Arbol', 'props', 'Align=alLeft;Width=150']),
    Dic(['classname', 'TSplitter', 'component', 'Separa']),
    Dic(['classname', 'TPageControl', 'component', 'Hojas', 'props', 'Align=alClient']),
    Dic(['classname', 'TButton', 'component', 'Uno', 'props', 'Left=200;Top=60'])], True, function(B: string): string
begin
  Result := SinExplicit(B);
end);
  var Par26 := Gemelos('Barras', 'project-vcl', '.dfm',
    [Dic(['classname', 'TPanel', 'component', 'Arriba', 'props', 'Align=alTop;Height=26'])]);
  var B1 := Par26[0];
  var B2 := Par26[1];
  Compara('T8 dos barras nuevas bajo un panel', B1, B2,
    [Dic(['classname', 'TToolBar', 'component', 'Barra1', 'props', 'Height=50']),
    Dic(['classname', 'TToolBar', 'component', 'Barra2', 'props', 'Height=86'])], True, function(B: string): string
begin
  Result := SinExplicit(B);
end);
  var Par27 := Gemelos('Paginas', 'project-vcl', '.dfm');
  var P1 := Par27[0];
  var P2 := Par27[1];
  Compara('T9 dos paginas con algo anclado', P1, P2,
    [Dic(['classname', 'TPageControl', 'component', 'Hojas', 'props', 'Align=alClient']),
    Dic(['classname', 'TTabSheet', 'component', 'Hoja1', 'parent', 'Hojas', 'props', 'Caption=''Uno''']),
    Dic(['classname', 'TEdit', 'component', 'Dato', 'parent', 'Hoja1', 'props',
    'Left=8;Top=8;Width=200;Anchors=[akLeft, akTop, akRight]']),
    Dic(['classname', 'TTabSheet', 'component', 'Hoja2', 'parent', 'Hojas', 'props', 'Caption=''Dos''']),
    Dic(['classname', 'TMemo', 'component', 'Notas', 'parent', 'Hoja2', 'props',
    'Left=8;Top=8;Width=200;Height=90;Anchors=[akLeft, akTop, akRight, akBottom]'])]);
  // T10
  var Filas1: TArray<TArray<string>> := [
    ['EventosVcl', 'project-vcl', '.dfm', 'TButton'],
    ['EventosFmx', 'project-fmx', '.fmx', 'TButton']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    Kind := Fila[1];
    Ext := Fila[2];
    var Clase := Fila[3];
    var Par28 := Gemelos(Nombre, Kind, Ext);
    var E1 := Par28[0];
    var E2 := Par28[1];
    for F in [E1, E2] do
    begin
      R := Llama('delphi_edit', ['path', ChangeFileExt(F, '') + '.pas', 'insert', 'metodo', 'inclass', 'TFormMain', 'visibility', 'published', 'code', '''
        procedure Clic(Sender: TObject);
        begin
          Tag := 1;
        end;
        ''']);
      Check(Format('fixture: el metodo Clic en %s', [Nombre]), not Fallo(R), Copy(R, 1, 300));
    end;
    // la del evento: el juicio, y otra vez con el en el texto
    Inc(MAXPasadas);
    Compara(Format('T10 con un evento, %s', [Nombre]), E1, E2,
      [Dic(['classname', Clase, 'component', 'Bot']), Dic(['classname', Clase, 'component', 'Bot1', 'props', 'OnClick=Clic']),
      Dic(['classname', Clase, 'component', 'Bot2']), Dic(['classname', Clase, 'component', 'Bot3', 'props', 'OnClick=Clic']),
      Dic(['classname', 'TEdit', 'component', 'Dato'])]);
    Dec(MAXPasadas);
    Check(Format('T10 ...con su linea escrita (%s)', [Nombre]), Veces('OnClick = Clic', LeeUnoTodo(E2)[0]) = 2);
  end;
  // T11
  var Par29 := Gemelos('Ramas', 'project-vcl', '.dfm');
  var U1 := Par29[0];
  var Pas := ChangeFileExt(U1, '') + '.pas';
  T := Crudo(Pas);
  N := TRegEx.Create('(interface\s+)uses\s+[^;]*;').Replace(T,
    '$1uses'#13#10'{$$IFDEF RARO}'#13#10'  Winapi.Windows, System.Classes, Vcl.Controls, Vcl.Forms, ' +
        'Vcl.StdCtrls;'#13#10'{$$ELSE}'#13#10'  Winapi.Windows, System.Classes, Vcl.Controls, Vcl.Forms;'#13#10'{$$ENDIF}', 1);
  EscribeCrudo(Pas, N);
  Check('fixture: el uses de la interfaz, en ramas', (N <> T) and N.Contains('{$ELSE}'));
  Antes := LeeUnoTodo(U1);
  R := Insert(U1, Dic(['classname', 'Vcl.ComCtrls.TMonthCalendar', 'component', 'Mes']));
  Check('T11 insert suelto de una clase que declaran dos unidades, con el uses en ramas: negado, nada escrito (con el ' +
      'nombre corto escribia el campo sin su unidad)', Fallo(R) and Es(R, SR_USES_EN_RAMAS_FMT) and
    Iguales(LeeUnoTodo(U1), Antes), Copy(R, 1, 400));
  // T12
  var LosMarco2: TArray<string> := ['Fmx', 'Vcl'];
  var LosKind2: TArray<string> := ['project-fmx', 'project-vcl'];
  var LosExt2: TArray<string> := ['.fmx', '.dfm'];
  var LosLados2: TArray<TArray<string>> := [['Top y Size.Height=30', 'Left x Size.Width=30',
    'TopCenter y Size.Height=30', 'LeftBottom x Size.Width=30'],
    ['alTop y Height=30', 'alLeft x Width=30']];
  for var N2 := 0 to 1 do
  begin
    Marco := LosMarco2[N2];
    Kind := LosKind2[N2];
    Ext := LosExt2[N2];
    var Lados := LosLados2[N2];
    for var Cual in Lados do
    begin
      var Suyo := Cual.Split([' ']);
      Lado := Suyo[0];
      var Par := Gemelos('Orden' + Marco + Lado, Kind, Ext);
      var Unas: TArray<TJson> := nil;
      Quiere := nil;
      for var I := 1 to 5 do
      begin
        Unas := Unas + [Dic(['classname', 'TPanel', 'component', Format('Fila%d', [I]), 'props',
          Format('Align=%s;%s', [Lado, Suyo[2]])])];
        Quiere := Quiere + [Format('Fila%d', [I])];
        Insert(Par[0], Unas[High(Unas)]);
      end;
      R := Insert(Par[1], Dic(['items', ListaJson(Unas)]));
      Check(Format('T12 %s %s: cinco sueltas, en su orden (ROJO contra la 1.37: 1 5 4 3 2)', [Marco, Lado]),
        Iguales(ALaVista(Par[0], Suyo[1]), Quiere), Junta(ALaVista(Par[0], Suyo[1])));
      Check(Format('T12 %s %s: ...y en tanda', [Marco, Lado]), not Fallo(R) and Iguales(ALaVista(Par[1], Suyo[1]), Quiere),
        Copy(R, 1, 300));
    end;
    if Ext = '.fmx' then
    begin
      // FMX ordena juntos Top, TopLeft, TopCenter y TopRight (FMX.Types, AlignObjects)
      var Par30 := Gemelos('Mezcla' + Marco, Kind, Ext);
      O1 := Par30[0];
      var LosDeArriba: TArray<string> := ['Top', 'TopCenter', 'TopLeft', 'Top', 'TopRight'];
      for var I := 1 to 5 do
        Insert(O1, Dic(['classname', 'TPanel', 'component', Format('Fila%d', [I]), 'props',
          Format('Align=%s;Size.Height=30', [LosDeArriba[I - 1]])]));
      Check('T12b Fmx: cinco de los que FMX apila juntos arriba, en su orden (ROJO en la r12: su lista eran tres nombres)',
        Iguales(ALaVista(O1, 'y'), CadaNumero(1, 5, function(I: Integer): string
begin
  Result := Format('Fila%d', [I]);
end)), Junta(ALaVista(O1, 'y')));
    end;
    var Donde := IfThen((Ext = '.fmx'), 'Position.Y=1', 'Top=1') + ';Align=' + IfThen((Ext = '.fmx'), 'Top', 'alTop');
    var Par31 := Gemelos('Sitio' + Marco, Kind, Ext,
      [Dic(['classname', 'TPanel', 'component', 'Fila1', 'props', Donde.Split([';'])[1]]),
      Dic(['classname', 'TPanel', 'component', 'Fila2', 'props', Donde.Split([';'])[1]])]);
    O1 := Par31[0];
    Insert(O1, Dic(['classname', 'TPanel', 'component', 'Fila3', 'props', Donde]));
    Check(Format('T12 %s: la que da su posicion, donde dice (tras la primera)', [Marco]),
      Iguales(ALaVista(O1, 'y'), ['Fila1', 'Fila3', 'Fila2']), Junta(ALaVista(O1, 'y')));
    Llama('delphi_edit', ['path', ChangeFileExt(O1, '') + '.pas', 'insert', 'metodo', 'inclass', 'TFormMain', 'visibility', 'published', 'code', '''
      procedure Clic(Sender: TObject);
      begin
        Tag := 1;
      end;
      ''']);
    R := Insert(O1, Dic(['classname', 'TPanel', 'component', 'Fila4', 'props', Donde.Split([';'])[1] + ';OnClick=Clic']));
    Check(Format('T12 %s: una suelta con un evento, tambien la ultima', [Marco]), not Fallo(R) and
      Iguales(ALaVista(O1, 'y'), ['Fila1', 'Fila3', 'Fila2', 'Fila4']), Dice([Junta(ALaVista(O1, 'y')), Copy(R, 1, 200)]));
  end;
  // T13 VCL, una tanda con un TabOrder pedido: el que se pidio, como en los sueltos (revisor de la 1.38: regresion contra la
  // 1.37, en tanda el tercero se quedaba con el 0)
  var Par32 := Gemelos('Orden', 'project-vcl', '.dfm');
  V1 := Par32[0];
  V2 := Par32[1];
  var Its := [Dic(['classname', 'TEdit', 'component', 'E1']), Dic(['classname', 'TEdit', 'component', 'E2']),
    Dic(['classname', 'TEdit', 'component', 'E3', 'props', 'TabOrder=1']), Dic(['classname', 'TButton', 'component', 'B4'])];
  for var It in Its do
    Insert(V1, It);
  R := Insert(V2, Dic(['items', ListaJson(Its)]));
  Check('T13 Vcl: el TabOrder pedido en una tanda es el de los sueltos, y el suyo (ROJO sin el arreglo: a 0)',
    not Fallo(R) and (Orden(V2) = Orden(V1)) and Orden(V2).Contains('E3=1 '),
    Dice([Orden(V1), Orden(V2), Copy(R, 1, 200)]));
  // T14 VCL, un padre que guarda a sus hijos en una COLECCION: el hijo entra en ella, como al soltarlo en el disenador
  // (revisor de la 1.38; la 1.37, igual: ControlCollection = <>, y el IDE lo quitaba al guardar). Con un boton, con uno
  // grafico y con uno que trae su TabOrder (esos dos no van "soltados" al juez del orden)
  for var Cls in ['TGridPanel', 'TRelativePanel', 'TStackPanel'] do
  begin
    var Par33 := Gemelos('Col' + Cls, 'project-vcl', '.dfm',
      [Dic(['classname', Cls, 'component', 'G1', 'props', 'Width=300;Height=200'])]);
    var C1 := Par33[0];
    var C2 := Par33[1];
    Its := [Dic(['classname', 'TButton', 'component', 'B1', 'parent', 'G1']),
      Dic(['classname', 'TLabel', 'component', 'L2', 'parent', 'G1']),
      Dic(['classname', 'TEdit', 'component', 'E3', 'parent', 'G1', 'props', 'TabOrder=0'])];
    R := Compara(Format('T14 %s', [Cls]), C1, C2, Its, True, function(B: string): string
begin
  Result := SinExplicit(B);
end);
    // (el orden dentro de la coleccion lo pone cada clase: un TStackPanel, las de ventana antes)
    Check(Format('T14 %s: los tres, en la coleccion de su padre, sueltos y en tanda (ROJO sin el arreglo: vacia)', [Cls]),
      Iguales(Ordena(Coleccion(C1)), ['B1', 'E3', 'L2']) and Iguales(Coleccion(C2), Coleccion(C1)),
      Dice([Junta(Coleccion(C1)), Junta(Coleccion(C2))]));
    Check(Format('T14 %s: ...y sin la nota de "no se pudo preguntar el orden"', [Cls]),
      Iguales(TJson.De(R)['inserted'].Textos, ['B1', 'L2', 'E3']) and not Es(R, SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT) and
      not Es(R, SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT), Copy(R, 1, 400));
    // ...y el que ya estaba en el form y se mueve dentro (set parent=): tambien es soltarlo
    var Filas3: TArray<TArray<string>> := [
      ['B8', 'TButton'],
      ['L9', 'TLabel']];
    for var Fila in Filas3 do
    begin
      N := Fila[0];
      var C := Fila[1];
      R := Insert(C1, Dic(['classname', C, 'component', N]));
      Check(Format('fixture: %s en el form de %s', [N, Cls]), not Fallo(R), Copy(R, 1, 200));
      R := Llama('delphi_designer', ['command', 'set', 'path', C1, 'component', N, 'parent', 'G1'], 300);
      Check(Format('T14 %s: %s movido dentro con set parent=, tambien en la coleccion', [Cls, N]), not Fallo(R) and
        MatchStr(N, Coleccion(C1)), Dice([Junta(Coleccion(C1)), Copy(R, 1, 300)]));
    end;
    // ...y el que SALE de el (set parent= al form): su padre viejo deja de nombrarlo en su coleccion. Se quedaba su elemento,
    // el IDE guardaba el control dos veces y lo guardado ya no se leia (rev8 de la 1.38, medido: ROJO contra d2cf0e4f). Con un
    // boton y con uno grafico, que no va "soltado" al juez del orden
    var Raiz := TRegEx.Match(TextoUtf8(C1), '\A' + 'object (\w+):').Groups[1].Value;
    for N in ['B8', 'L9'] do
    begin
      R := Llama('delphi_designer', ['command', 'set', 'path', C1, 'component', N, 'parent', Raiz], 300);
      Check(Format('T14 %s: %s sacado con set parent=: su padre viejo ya no lo nombra en su coleccion', [Cls, N]),
        (TJson.De(R)['moved'].Txt = N) and not MatchStr(N, Coleccion(C1)), Dice([Junta(Coleccion(C1)), Copy(R, 1, 300)]));
    end;
    Check(Format('T14 %s: ...y los tres que se quedan siguen en ella', [Cls]),
      Iguales(Ordena(Coleccion(C1)), ['B1', 'E3', 'L2']), Junta(Coleccion(C1)));
  end;
  // T14b FMX: en un TGridPanelLayout cada hijo recibe su celda tambien SUELTO: el que no tiene tabulador (un TText, un
  // TRectangle) no entraba en su padre como lo mete el disenador y se quedaba sin ella; en tanda, todos
  var Par34 := Gemelos('ColFmx', 'project-fmx', '.fmx',
    [Dic(['classname', 'TGridPanelLayout', 'component', 'GL', 'props', 'Size.Width=300;Size.Height=200'])]);
  var G1f := Par34[0];
  var G2f := Par34[1];
  Its := [Dic(['classname', 'TText', 'component', 'T1', 'parent', 'GL']),
    Dic(['classname', 'TRectangle', 'component', 'R1', 'parent', 'GL']),
    Dic(['classname', 'TButton', 'component', 'B1', 'parent', 'GL'])];
  Compara('T14b Fmx TGridPanelLayout', G1f, G2f, Its);
  Check('T14b Fmx: los tres con su celda, sueltos y en tanda (ROJO sin el arreglo: suelto, solo el boton)',
    Iguales(Coleccion(G1f), ['T1', 'R1', 'B1']) and Iguales(Coleccion(G2f), ['T1', 'R1', 'B1']),
    Dice([Junta(Coleccion(G1f)), Junta(Coleccion(G2f))]));
  // T15 un control que su padre NO admite: el form no cargaria con el (lo dice la VCL, al leerlo o al soltarlo), y no se
  // escribe (revisor de la 1.38; la 1.37, igual: se escribia y contestaba ok)
  var Par35 := Gemelos('NoCabe', 'project-vcl', '.dfm',
    [Dic(['classname', 'TCategoryPanelGroup', 'component', 'G1']),
    Dic(['classname', 'TGridPanel', 'component', 'Fija', 'props', 'ExpandStyle=emFixedSize;Top=220'])]);
  var K1 := Par35[0];
  for var Cual := 1 to 4 do
  begin
    R := Insert(K1, Dic(['classname', 'TButton', 'component', Format('Celda%d', [Cual]), 'parent', 'Fija']));
    Check(Format('fixture: la celda %d de una rejilla fija de 2 x 2', [Cual]), not Fallo(R), Copy(R, 1, 300));
  end;
  Antes := LeeUnoTodo(K1);
  R := Insert(K1, Dic(['classname', 'TButton', 'component', 'B1', 'parent', 'G1']));
  Check('T15 un TButton en un TCategoryPanelGroup: negado con lo que dice el cargador (DSGN-279), nada escrito', Fallo(R) and
    Es(R, SR_DESIGNER_NO_CARGA_CON_EL_FMT) and R.Contains('CategoryPanel') and Iguales(LeeUnoTodo(K1), Antes), Copy(R, 1, 400));
  R := Insert(K1, Dic(['items', Lista([Obj(['classname', 'TButton', 'component', 'B1', 'parent', 'G1']),
    Obj(['classname', 'TButton', 'component', 'B2'])])]));
  Check('T15 ...y en una tanda: negada entera, nada escrito', Fallo(R) and Iguales(LeeUnoTodo(K1), Antes), Copy(R, 1, 400));
  R := Insert(K1, Dic(['classname', 'TButton', 'component', 'Quinta', 'parent', 'Fija']));
  // (DSGN-280: con el escrito el form SI carga, y el IDE lo quita al guardar. Decia DSGN-279, "a program would fail when it
  // creates the form", que no es verdad ahi - rev8 de la 1.38, medido)
  Check('T15 el quinto en una rejilla FIJA de cuatro celdas: negado con lo que dice la VCL al soltarlo (DSGN-280), nada ' +
      'escrito', Fallo(R) and Es(R, SR_DESIGNER_PADRE_NO_LO_QUIERE_FMT) and R.Contains('fixed size') and
    Iguales(LeeUnoTodo(K1), Antes), Copy(R, 1, 400));
  // ...y por la otra puerta que mete un control en un padre, set parent= (rev8 de la 1.38: ROJO contra d2cf0e4f - se escribia
  // y contestaba ok; en el grupo de categorias el form dejaba de cargar)
  R := Insert(K1, Dic(['classname', 'TButton', 'component', 'Suelto', 'props', 'Left=300;Top=10']));
  Check('fixture: un boton suelto en el form', not Fallo(R), Copy(R, 1, 300));
  Antes := LeeUnoTodo(K1);
  var Filas4: TArray<TArray<string>> := [
    ['G1', SR_DESIGNER_NO_CARGA_CON_EL_FMT, 'un TCategoryPanelGroup (DSGN-279)'],
    ['Fija', SR_DESIGNER_PADRE_NO_LO_QUIERE_FMT, 'la rejilla fija y llena (DSGN-280)']];
  for var Fila in Filas4 do
  begin
    var Padre := Fila[0];
    var Mensaje := Fila[1];
    var Que := Fila[2];
    R := Llama('delphi_designer', ['command', 'set', 'path', K1, 'component', 'Suelto', 'parent', Padre], 300);
    Check(Format('T15 set parent= a %s: negado, nada escrito', [Que]), Fallo(R) and Es(R, Mensaje) and
      Iguales(LeeUnoTodo(K1), Antes), Copy(R, 1, 400));
  end;
  // ...y sacar uno de una rejilla cuando el juez del orden no contesta (un TTimer escrito a mano dentro de un panel): negado
  // (DSGN-281). ROJO contra 96523b8a: se movia por el texto y la rejilla lo seguia teniendo en su coleccion - dos padres, y lo
  // que guardaba el IDE ya no se leia (rev11 de la 1.38). El que no esta en ninguna se mueve igual
  for var Nuevo in [Dic(['classname', 'TPanel', 'component', 'Destino', 'props', 'Left=300;Top=60']),
    Dic(['classname', 'TTimer', 'component', 'Reloj'])] do
  begin
    R := Insert(K1, Nuevo);
    Check(Format('fixture: %s', [Nuevo.Debe('component').Txt]), not Fallo(R), Copy(R, 1, 300));
  end;
  var Ls := TalCual(K1).Split([#13#10]);
  var Ini := IndiceDe(Ls, function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('object Reloj:');
end);
  var Fin := Ini;
  while Ls[Fin].Trim <> 'end' do
    Inc(Fin);
  var Bloque := Tajada(Ls, Ini, Fin + 1);
  Delete(Ls, Ini, Fin + 1 - Ini);
  var P := IndiceDe(Ls, function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('object Destino:');
end);
  var Pfin := P;
  while Ls[Pfin] <> '  end' do
    Inc(Pfin);
  System.Insert(Cada(Bloque, function(L: string): string
begin
  Result := '  ' + L;
end), Ls, Pfin);
  Escribe(K1, string.Join(#13#10, Ls));
  Antes := LeeUnoTodo(K1);
  R := Llama('delphi_designer', ['command', 'set', 'path', K1, 'component', 'Celda1', 'parent', 'Destino'], 300);
  Check('T15 sacar un boton de una rejilla sin el juez del orden: negado (DSGN-281), nada escrito', Fallo(R) and
    Es(R, SR_DESIGNER_SIGUE_EN_SU_PADRE_FMT) and Iguales(LeeUnoTodo(K1), Antes), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'set', 'path', K1, 'component', 'Suelto', 'parent', 'Destino'], 300);
  Check('T15 (guarda) ...y uno que no esta en ninguna coleccion se mueve, con su nota (DSGN-145)',
    (TJson.De(R)['moved'].Txt = 'Suelto') and Es(R, SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT), Copy(R, 1, 500));
  // T16 FRAMES alineados arriba sin dar su posicion, entre dos paneles: a la vista, en el orden en que se piden, sueltos y en
  // tanda, en los dos marcos (revisor de la 1.38; la 1.37, igual: en la VCL salian 1 4 3 2 5 y en FMX el ultimo panel por
  // medio). Un frame solo pasa por el juez del orden, y su bloque se escribia en 10,10
  var Filas5: TArray<TArray<string>> := [
    ['Vcl', 'vcl', '.dfm', 'alTop', 'Top=1'],
    ['Fmx', 'fmx', '.fmx', 'Top', 'Position.Y=1']];
  for var Fila in Filas5 do
  begin
    Marco := Fila[0];
    Kind := Fila[1];
    Ext := Fila[2];
    Lado := Fila[3];
    var Sitio := Fila[4];
    var Par36 := Gemelos('Marcos' + Marco, 'project-' + Kind, Ext);
    var M1 := Par36[0];
    var M2 := Par36[1];
    for F in [M1, M2] do
    begin
      R := Llama('delphi_create', ['kind', 'frame-' + Kind, 'name', 'UFr', 'project', ExtractFileDir(F) + '\App.dproj']);
      Check(Format('fixture: un frame en el proyecto de %s', [ExtractFileName(ExtractFileDir(F))]), not Fallo(R),
        Copy(R, 1, 200));
    end;
    var Filas: TArray<TJson> := nil;
    for var I := 1 to 5 do
      Filas := Filas + [Dic(['classname', (if (I = 1) or (I = 5) then 'TPanel' else 'TFrameUFr'), 'component',
        Format('Fila%d', [I]), 'props', 'Align=' + Lado])];
    Quiere := CadaNumero(1, 5, function(I: Integer): string
begin
  Result := Format('Fila%d', [I]);
end);
    for var It in Filas do
    begin
      R := Insert(M1, It);
      Check(Format('fixture: %s, suelto en %s', [It['component'].Txt, Marco]), not Fallo(R), Copy(R, 1, 200));
    end;
    R := Insert(M2, Dic(['items', ListaJson(Filas)]));
    Check(Format('T16 %s: un panel, tres frames y otro panel alineados arriba, sueltos, en su orden (ROJO sin el arreglo)',
      [Marco]), Iguales(ALaVista(M1, 'y'), Quiere), Junta(ALaVista(M1, 'y')));
    Check(Format('T16 %s: ...y en tanda', [Marco]), not Fallo(R) and Iguales(ALaVista(M2, 'y'), Quiere),
      Dice([Junta(ALaVista(M2, 'y')), Copy(R, 1, 300)]));
    R := Insert(M1, Dic(['classname', 'TFrameUFr', 'component', 'Fila6', 'props', Format('%s;Align=%s', [Sitio, Lado])]));
    Check(Format('T16 %s: el frame que da su posicion, donde dice (tras la primera)', [Marco]), not Fallo(R) and
      Iguales(ALaVista(M1, 'y'), ['Fila1', 'Fila6'] + Copy(Quiere, 1, MaxInt)), Dice([Junta(ALaVista(M1, 'y')), Copy(R, 1, 200)]));
  end;
  // T17 un componente de una clase que ningun paquete carga, en el form de antes, en los dos marcos
  var Filas6: TArray<TArray<string>> := [
    ['Vcl', 'vcl', '.dfm'],
    ['Fmx', 'fmx', '.fmx']];
  for var Fila in Filas6 do
  begin
    Marco := Fila[0];
    Kind := Fila[1];
    Ext := Fila[2];
    var Par37 := Gemelos('Raro' + Marco, 'project-' + Kind, Ext, [Dic(['classname', 'TButton', 'component', 'Viejo'])]);
    var R1 := Par37[0];
    var R2 := Par37[1];
    for F in [R1, R2] do
    begin
      Ls := TalCual(F).Split([#13#10]);
      Fin := MaxIntValue(IndicesDe(Ls, function(const L: string): Boolean
begin
  Result := L = 'end';
end));
      System.Insert(['  object Raro1: TClaseSinPaquete', '    Left = 300', '    Top = 200', '  end'], Ls, Fin);
      Escribe(F, string.Join(#13#10, Ls));
    end;
    R := Compara(Format('T17 %s, con uno de una clase sin paquete', [Marco]), R1, R2,
      [Dic(['classname', 'TPanel', 'component', 'Caja', 'props', 'Width=300;Height=200']),
      Dic(['classname', 'TLabel', 'component', 'Rotulo', 'parent', 'Caja']),
      Dic(['classname', 'TEdit', 'component', 'Dato', 'parent', 'Caja', 'props', 'TabOrder=0']),
      Dic(['classname', 'TLabel', 'component', 'Suelto1']), Dic(['classname', 'TButton', 'component', 'Suelto2']),
      Dic(['classname', 'TEdit', 'component', 'Otro', 'parent', 'Caja'])]);
    var Notas := PorClave(TJson.De(R)['items'].Lista, 'inserted', 'orderNote');
    Check(Format('T17 %s: ...los del form, con su nota; los de dentro de Caja, sin ella', [Marco]),
      Iguales(Ordena(LosQue(Notas.Textos, function(const N: string): Boolean
begin
  Result := Notas.Debe(N).Algo;
end)), ['Caja', 'Suelto1', 'Suelto2']) and Es(Notas.Debe('Caja').Txt, SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT) and
  Es(Notas.Debe('Caja').Txt, SR_DESIGNER_ORDEN_SIN_CLASE_FMT), Notas.Txt);
  end;
  // T18 lo mismo con otro form en la carpeta (la clase que falta se busca en el) y con un evento
  var Par38 := Gemelos('Vecinos', 'project-vcl', '.dfm', [Dic(['classname', 'TButton', 'component', 'Viejo'])]);
  V1 := Par38[0];
  V2 := Par38[1];
  for F in [V1, V2] do
  begin
    var D := ExtractFileDir(F);
    R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UVecino', 'project', D + '\App.dproj']);
    Check('fixture: otro form en la carpeta', not Fallo(R), Copy(R, 1, 200));
    R := Llama('delphi_edit', ['path', ChangeFileExt(F, '') + '.pas', 'insert', 'metodo', 'inclass', 'TFormMain', 'visibility', 'published', 'code', '''
      procedure Clic(Sender: TObject);
      begin
        Tag := 1;
      end;
      ''']);
    Check('fixture: el metodo Clic', not Fallo(R), Copy(R, 1, 300));
    Ls := TalCual(F).Split([#13#10]);
    Fin := MaxIntValue(IndicesDe(Ls, function(const L: string): Boolean
begin
  Result := L = 'end';
end));
    System.Insert(['  object Raro1: TClaseSinPaquete', '    Left = 300', '    Top = 200', '  end'], Ls, Fin);
    Escribe(F, string.Join(#13#10, Ls));
  end;
  // el juez del orden con los vecinos y sin ellos; el evento, otra; y ni una mas
  Inc(MAXPasadas);
  Compara('T18 con un evento y otro form al lado', V1, V2,
    [Dic(['classname', 'TPanel', 'component', 'Caja', 'props', 'Width=300;Height=200']),
    Dic(['classname', 'TButton', 'component', 'Bot1', 'parent', 'Caja', 'props', 'OnClick=Clic']),
    Dic(['classname', 'TButton', 'component', 'Bot2', 'parent', 'Caja', 'props', 'Left=90;OnClick=Clic'])]);
  Dec(MAXPasadas);
end;

initialization
  Apunta('insert_juntas_138', 'insert juntas 1.38', TInsertJuntas138);

end.
