unit Bat.SetMoverJuez135;

{ W3l de la 1.35 (Z3a#4 y Z3a#6 de las revisiones del 17-dic, medidos el 18-dic por un agente con
  sondas y relanzados): lo que el juez del IDE escribe en un componente que el gesto toca, y en el que
  se mueve.

    D1 (Z3a#4) un TMemo alClient con su bloque escrito a mano en otro orden (Align antes que Top), vecino
       de un panel alTop; `set Panel1 Height=80`: el memo realineado no repite ninguna propiedad y cada
       una de las que othersWritten dice escritas esta en su bloque. ROJA contra el build sin el arreglo:
       `Top` dos veces (la insercion y la sustitucion caian en la misma linea y la segunda pisaba la
       primera), TabOrder dicho y no escrito.
    D2 (Z3a#6) `set PanelC parent=PanelB` de un panel alClient de un padre de 200x100 a uno de 400x300:
       el movido sale con el tamano de su padre nuevo (398x298, lo que escribe el IDE) y sin Explicit*;
       su hijo, 396x296. ROJA: el movido se quedaba 198x98 con sus Explicit* y su hijo mayor que el.
    D3 control: el mismo D1 con el bloque en el orden del IDE: igual que siempre, sin repetidas y Top 80.
    (D1 pide ademas que othersWritten diga algo del memo y que su Top quede en 80: con la lista vacia
    pasaba en vacio; M5 del revisor del paisaje de la ronda de la 1.35)
    D4 (M1 del revisor de correccion de la ronda) line/endLine de set parent= son las del bloque del
       movido como queda escrito: eran las de antes del juez del orden y de lo que hizo en otros.
    D5 (L1 de la misma ronda) othersWritten / othersRemoved no nombran al movido (dicen OTROS,
       DSGN-207): lo suyo va en loadWritten / loadRemoved con DSGN-270.

  De tests\python\test_set_mover_juez_135.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: W3l, el juez en el componente que el gesto toca y en el que se mueve';

type
  TSetMoverJuez135 = class(TPrueba)
  strict private
    function Dsg(const Kw: array of const): string;
    function Proyecto(const Sub: string): string;
    function Bloque(const ElTexto: string; const Nombre: string): TArray<string>;
    function Donde(const ElTexto: string; const Nombre: string): TArray<string>;
    function Propias(const LasLineas: TArray<string>): TArray<string>;
    procedure MemoAMano(const Form: string; const Props: TArray<string>);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TSetMoverJuez135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TSetMoverJuez135.Dsg(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

function TSetMoverJuez135.Proyecto(const Sub: string): string;
begin
  var Dir := Jaula + '\' + Sub;
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'P', 'dir', Dir]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 300));
  Result := Ficheros(Dir, '*.dfm')[0];
end;

{ Las lineas del bloque 'object <nombre>:', por su sangria. }
function TSetMoverJuez135.Bloque(const ElTexto: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := Lineas(ElTexto);
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    var T := Palabras(L.Trim);
    if (Length(T) > 1) and MatchStr(T[0], ['object', 'inherited', 'inline']) and (T[1].TrimRight([':']) = Nombre) then
    begin
      var Ind := Length(L) - Length(L.TrimLeft);
      var Sale: TArray<string> := [L];
      for var M in Copy(LasLineas, I + 1, MaxInt) do
      begin
        Sale := Sale + [M];
        if (M.Trim = 'end') and (Length(M) - Length(M.TrimLeft) = Ind) then
          Break;
      end;
      Exit(Sale);
    end;
  end;
  Result := nil;
end;

{ (primera, ultima) linea 1-based del bloque 'object <nombre>:'. }
function TSetMoverJuez135.Donde(const ElTexto: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := Lineas(ElTexto);
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    var T := Palabras(L.Trim);
    if (Length(T) > 1) and MatchStr(T[0], ['object', 'inherited', 'inline']) and (T[1].TrimRight([':']) = Nombre) then
    begin
      var Ind := Length(L) - Length(L.TrimLeft);
      for var K := I + 1 to Length(LasLineas) - 1 do
      begin
        if (LasLineas[K].Trim = 'end') and (Length(LasLineas[K]) - Length(LasLineas[K].TrimLeft) = Ind) then
        begin
          Exit(TArray<string>.Create(IntToStr(I + 1), IntToStr(K + 1)));
        end;
      end;
    end;
  end;
  Result := nil;
end;

{ Las propiedades del propio bloque (no las de sus hijos): las de su primer nivel. }
function TSetMoverJuez135.Propias(const LasLineas: TArray<string>): TArray<string>;
begin
  if LasLineas = nil then
    Exit(nil);
  var Ind := Length(LasLineas[0]) - Length(LasLineas[0].TrimLeft) + 2;
  Result := Cada(LosQue(Copy(LasLineas, 1, Length(LasLineas) - 2), function(const L: string): Boolean
    begin
      Result := (Sangria(L) = Ind) and L.Contains(' = ');
    end), function(L: string): string
    begin
      Result := L.Trim;
    end);
end;

procedure TSetMoverJuez135.MemoAMano(const Form: string; const Props: TArray<string>);
begin
  var ElTexto := TalCual(Form);
  var Viejo := string.Join(#13#10, Bloque(ElTexto, 'Memo1'));
  var Nuevo := string.Join(#13#10, TArray<string>.Create('  object Memo1: TMemo') + Cada(Props, function(P: string): string
begin
  Result := '    ' + P;
end) + TArray<string>.Create('  end'));
  Exige(ElTexto.Contains(Viejo), 'no esta el bloque del memo');
  EscribeCrudo(Form, AUtf8(ElTexto.Replace(Viejo, Nuevo)));
end;

procedure TSetMoverJuez135.Mide;
var
  Form: string;
  J: TJson;
  R: string;
begin
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Exige(TablaLista(R), Dice([Fw, Copy(R, 1, 300)]));
  end;
  var LosEtiqueta_1: TArray<string> := ['D1', 'D3'];
  var LosOrden1: TArray<TArray<string>> := [['Align = alClient', 'Top = 41', 'Height = 379'],
    ['Left = 0', 'Top = 41', 'Width = 620', 'Height = 379', 'Align = alClient', 'TabOrder = 1']];
  for var N1 := 0 to 1 do
  begin
    var Etiqueta_ := LosEtiqueta_1[N1];
    var Orden := LosOrden1[N1];
    Form := Proyecto(Etiqueta_.ToLower);
    R := Dsg(['command', 'insert', 'path', Form, 'items',
      Lista([Obj(['classname', 'TPanel', 'component', 'Panel1', 'props', 'Align=alTop;Height=41']),
      Obj(['classname', 'TMemo', 'component', 'Memo1', 'props', 'Align=alClient'])])]);
    Exige(not Fallo(R), Copy(R, 1, 300));
    MemoAMano(Form, Orden);
    R := Dsg(['command', 'set', 'path', Form, 'component', 'Panel1', 'prop', 'Height', 'value', '80']);
    J := TJson.De(R);
    var Props := Propias(Bloque(TalCual(Form), 'Memo1'));
    var LosNombres := Cada(Props, function(P: string): string
begin
  Result := P.Split([' = '])[0];
end);
    var Repetidas := Ordena(LosQue(LosNombres, function(const N: string): Boolean
begin
  Result := (Length(LosQue(LosNombres, function(const X: string): Boolean
begin
  Result := X = N;
end)) > 1);
end));
    var Dichas := Cada(LosQue(J['othersWritten'].Textos, function(const W: string): Boolean
begin
  Result := W.StartsWith('Memo1: ');
end), function(W: string): string
begin
  Result := EnDos(W, ': ')[1];
end);
    if Etiqueta_ = 'D1' then
    begin
      Check('D1 un bloque escrito a mano (Align antes que Top) y set Panel1 Height=80: ninguna propiedad repetida en el ' +
          'memo realineado', not Fallo(R) and (Repetidas = nil), Dice([Junta(Repetidas), Junta(Props)]));
      Check('D1 ...y othersWritten dice algo del memo, y cada propiedad que dice escrita esta en su bloque, Top = 80 ' +
          'entre ellas', (Length(Dichas) > 0) and Todos(Dichas, function(const D: string): Boolean
begin
  Result := MatchStr(D, Props);
end) and MatchStr('Top = 80', Props), Dice([Junta(Dichas), Junta(Props)]));
    end
    else
      Check('D3 control: el bloque en el orden del IDE, igual que siempre: sin repetidas y Top = 80', not Fallo(R) and
        (Repetidas = nil) and MatchStr('Top = 80', Props), Junta(Props));
  end;
  Form := Proyecto('d2');
  R := Dsg(['command', 'insert', 'path', Form, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'PanelA', 'props', 'Left=0;Top=0;Width=200;Height=100']),
    Obj(['classname', 'TPanel', 'component', 'PanelB', 'props', 'Left=0;Top=150;Width=400;Height=300']),
    Obj(['classname', 'TPanel', 'component', 'PanelC', 'parent', 'PanelA', 'props', 'Align=alClient']),
    Obj(['classname', 'TMemo', 'component', 'Memo1', 'parent', 'PanelC', 'props', 'Align=alClient'])])]);
  Exige(not Fallo(R), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Form, 'component', 'PanelC', 'parent', 'PanelB']);
  var ElTexto := TalCual(Form);
  var Movido := Propias(Bloque(ElTexto, 'PanelC'));
  var Hijo := Propias(Bloque(ElTexto, 'Memo1'));
  Check('D2 set PanelC parent=PanelB (alClient, de 200x100 a 400x300): el movido con el tamano del padre nuevo, 398x298 ' +
      'como lo escribe el IDE', not Fallo(R) and MatchStr('Width = 398', Movido) and MatchStr('Height = 298', Movido),
    Dice([Copy(R, 1, 300), Junta(Movido)]));
  Check('D2 ...sin sus Explicit* viejos, y su hijo 396x296', not Alguno(Movido, function(const P: string): Boolean
begin
  Result := P.StartsWith('Explicit');
end) and MatchStr('Width = 396', Hijo) and MatchStr('Height = 296', Hijo), Dice([Junta(Movido), Junta(Hijo)]));
  J := TJson.De(R);
  Check('D4 line/endLine de set parent= son las del bloque del movido como queda escrito',
    Iguales([J['line'].Txt, J['endLine'].Txt], Donde(ElTexto, 'PanelC')),
    Dice([J['line'].Txt, J['endLine'].Txt, Junta(Donde(ElTexto, 'PanelC'))]));
  var Otros := J['othersWritten'].Textos + J['othersRemoved'].Textos;
  var Suyas := J['loadWritten'].Textos + J['loadRemoved'].Textos;
  Check('D5 othersWritten / othersRemoved no nombran al movido; lo suyo va en loadWritten / loadRemoved con DSGN-270',
    not Alguno(Otros, function(const W: string): Boolean
begin
  Result := W.StartsWith('PanelC: ');
end) and (Length(Suyas) > 0) and Todos(Suyas, function(const W: string): Boolean
begin
  Result := W.StartsWith('PanelC: ');
end) and Abre(J['loadNote'].Txt, SN_DESIGNER_MOVIDO_CARGA_FMT), Dice([Junta(Otros), Junta(Suyas), J['loadNote'].Txt]));
end;

initialization
  Apunta('set_mover_juez_135', '1.35: W3l, el juez en el componente que el gesto toca y en el que se mueve', TSetMoverJuez135);

end.
