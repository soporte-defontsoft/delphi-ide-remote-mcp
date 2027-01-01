unit Bat.InsertDentro139;

{ delphi_designer insert de un componente DENTRO de otro que no es un control (E1 de la 1.39).

  Tres informes de campo (7, 24 y 26-dic-2026): un TMenuItem en su menu -"el caso mas comun en VCL"-, una animacion FMX en
  su control. insert se negaba y habia que escribir a mano el bloque, el campo y el uses. Quien dice si vale es la propia
  clase, cargada por el lector del IDE con el bloque donde se pide: en cual ha quedado (HasParent, GetParentComponent). Sin
  Left/Top: en los 669 forms de los ejemplos de Delphi, ninguno de los ~1.500 que viven en otro los lleva.

    D1 VCL: un TMenuItem en un TPopupMenu: su bloque dentro, sin Left/Top, su campo y su unidad (ROJO con la 1.38: DSGN-210)
    D2 ...otro detras, y uno dentro de el (un submenu); en un TMainMenu tambien
    D3 el menu y sus opciones en UNA llamada (items=), como lo pidio el informe
    D4 un campo en su consulta (TStringField en un TFDQuery), con su FieldName y su Size
    D5 una accion en su lista, y un boton que la usa
    D6 un enlace de LiveBindings en su TBindingsList
    D7 FMX: una animacion y un efecto en su control, con sus propiedades
    D8 FMX: las Keys de una TFloatKeyAnimation, con set
    D9 FMX: un TMenuItem en un TMainMenu, en un TPopupMenu y en otro TMenuItem
    D10 un data module: un campo en su consulta
    D11 en el menu que hereda un form, que aqui no tenia bloque
    T1 en UNA llamada (items=), lo mismo que de una en una, byte a byte: menus con sus opciones, un campo, acciones, un
       TTimer por medio y controles
    T2 ocho botones con un TTimer por medio: los botones, en dos tandas de una carga y no de uno en uno (ROJO con la 1.38: la
       pieza no visual mandaba la lista entera de una en una)
    M1 set parent= lleva un TMenuItem a otro menu y dentro de otra opcion, con su evento y sus hijos
    M2 ...y se niega, sin escribir, donde su clase no se queda: en un panel, en el form; un TTimer en un menu
    R1 lo que ese padre no toma, negado y nada escrito: un TMenuItem en un panel, un TTimer en un menu, un campo en un menu
    R2 sin parent=, un TMenuItem se sigue negando, y dice parent=
    R3 FMX: un boton en un menu se niega, como siempre
    B1 check-binding limpio en los tres
    B2 los proyectos compilan
    B3 delete se lleva el componente de dentro y su campo

  De tests\python\test_insert_dentro_139.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.JSON, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TInsertDentro139 = class(TPrueba)
  strict private
    function Dis(const Cmd: string; const Form: string; Kw: TJson): string;
    procedure Pon_(out ASale1: string; out ASale2: TJson; const Form: string; const Cls: string; const Nombre: string; const Parent: string = ''; const Props: string = '');
    function Pon_Todo(const Form: string; const Cls: string; const Nombre: string; const Parent: string = ''; const Props: string = ''): TArray<string>;
    function Arbol(const Form: string): TJson;
    function Esta(const Form: string; const Nombre: string; const Cls: string; const Padre: string): Boolean;
    function Campo(const Form: string; const Nombre: string; const Cls: string): Boolean;
    procedure Crea(out ASale1: string; out ASale2: string; const Kind: string; const Nombre: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TInsertDentro139.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TInsertDentro139.Dis(const Cmd: string; const Form: string; Kw: TJson): string;
begin
  Result := Llama('delphi_designer', Con(Dic(['command', Cmd, 'path', Form]), Kw), 300);
end;

procedure TInsertDentro139.Pon_(out ASale1: string; out ASale2: TJson; const Form: string; const Cls: string; const Nombre: string; const Parent: string = ''; const Props: string = '');
begin
  var Kw := Dic(['classname', Cls, 'component', Nombre]);
  if Parent <> '' then
    Kw := Mas(Kw, ['parent', Parent]);
  if Props <> '' then
    Kw := Mas(Kw, ['props', Props]);
  var R := Dis('insert', Form, Kw);
  ASale1 := R;
  ASale2 := TJson.De(R);
end;

function TInsertDentro139.Pon_Todo(const Form: string; const Cls: string; const Nombre: string; const Parent: string = ''; const Props: string = ''): TArray<string>;
begin
  var V1: string;
  var V2: TJson;
  Pon_(V1, V2, Form, Cls, Nombre, Parent, Props);
  Result := [V1, V2.Txt];
end;

{ Cada componente del form, de su texto: su clase, su padre y sus lineas propias. }
function TInsertDentro139.Arbol(const Form: string): TJson;
begin
  var Pila: TArray<string> := nil;
  var Sangrias: TArray<Integer> := nil;
  var Sale := TJSONObject.Create;
  for var L in Lineas(TalCual(Form)) do
  begin
    var Hondo := Length(L) - Length(L.TrimLeft);
    var M := TRegEx.Match(L, '^\s*(?:object|inherited|inline) (\w+): (\w+)');
    if M.Success then
    begin
      Sale.RemovePair(M.Groups[1].Value).Free;
      Sale.AddPair(M.Groups[1].Value, Obj(['clase', M.Groups[2].Value, 'padre', (if Pila <> nil then Pila[High(Pila)] else ''),
        'props', TJSONArray.Create]));
      Pila := Pila + [M.Groups[1].Value];
      Sangrias := Sangrias + [Hondo];
    end
    else if (Pila <> nil) and (L.Trim = 'end') and (Hondo = Sangrias[High(Sangrias)]) then
    begin
      SetLength(Pila, Length(Pila) - 1);
      SetLength(Sangrias, Length(Sangrias) - 1);
    end
    else if Pila <> nil then
      ((Sale.GetValue(Pila[High(Pila)]) as TJSONObject).GetValue('props') as TJSONArray).Add(L.Trim);
  end;
  Result := TJson.De(EnJson(Sale));
end;

{ Dentro de su padre, con su clase y sin Left ni Top. }
function TInsertDentro139.Esta(const Form: string; const Nombre: string; const Cls: string; const Padre: string): Boolean;
begin
  var T := Arbol(Form)[Nombre];
  Result := T.Hay and (T['clase'].Txt = Cls) and (T['padre'].Txt = Padre) and
    not Alguno(T['props'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Left = ') or X.StartsWith('Top = ');
end);
end;

function TInsertDentro139.Campo(const Form: string; const Nombre: string; const Cls: string): Boolean;
begin
  Result := TRegEx.Match(TalCual(ChangeFileExt(Form, '') + '.pas'), Format('(?m)^\s+%s: %s;', [Nombre, Cls])).Success;
end;

procedure TInsertDentro139.Crea(out ASale1: string; out ASale2: string; const Kind: string; const Nombre: string);
begin
  var D := Jaula + '\' + Nombre;
  Llama('delphi_create', ['kind', Kind, 'name', Nombre, 'dir', D], 120);
  var F := LosQue(Nombres(D), function(const XLeido: string): Boolean
begin
  Result := (XLeido.ToLower.EndsWith('.dfm') or XLeido.ToLower.EndsWith('.fmx'));
end);
  ASale1 := D + '\' + Nombre + '.dproj';
  ASale2 := (if (F <> nil) then D + '\' + F[0] else '');
end;

procedure TInsertDentro139.Mide;
begin
  var SRV_ := Base + '\srv';
  Arranca([], 300);
  var VCL: string;
  var W: string;
  Crea(VCL, W, 'project-vcl', 'Ventana');
  var FMX: string;
  var X: string;
  Crea(FMX, X, 'project-fmx', 'Efectos');
  Tablas(Srv);
  // VCL
  var Sobra65: string;
  var Sobra66: TJson;
  Pon_(Sobra65, Sobra66, W, 'TPopupMenu', 'PopupMenu1');
  var R: string;
  var J: TJson;
  Pon_(R, J, W, 'TMenuItem', 'Abrir1', 'PopupMenu1', 'Caption=Abrir');
  Check('D1 un TMenuItem en su TPopupMenu: dentro, sin Left/Top, con su campo (ROJO con la 1.38: DSGN-210)',
    Esta(W, 'Abrir1', 'TMenuItem', 'PopupMenu1') and Campo(W, 'Abrir1', 'TMenuItem') and
    Arbol(W)['Abrir1']['props'].Trae('Caption = ''Abrir''') and (J['parent'].Txt = 'PopupMenu1') and
    J['nonVisual'].Si, Dice([Copy(R, 1, 400), Copy(W, 1, 400)]));
  Check('D1 ...y la nota dice donde quedo, no un Left/Top', J['note'].Trae('PopupMenu1') and not J['note'].Trae('Left/Top'),
    J['note'].Txt);
  var Sobra67: string;
  var Sobra68: TJson;
  Pon_(Sobra67, Sobra68, W, 'TMenuItem', 'Cerrar1', 'PopupMenu1', 'Caption=Cerrar;ShortCut=16471');
  var Sobra69: string;
  var Sobra70: TJson;
  Pon_(Sobra69, Sobra70, W, 'TMenuItem', 'Reciente1', 'Abrir1', 'Caption=Reciente');
  var Sobra71: string;
  var Sobra72: TJson;
  Pon_(Sobra71, Sobra72, W, 'TMainMenu', 'MainMenu1');
  Pon_(R, J, W, 'TMenuItem', 'Archivo1', 'MainMenu1', 'Caption=Archivo');
  var LosNombres := Arbol(W).Textos;
  Check('D2 otro detras, uno dentro de otro y uno en un TMainMenu', Esta(W, 'Cerrar1', 'TMenuItem', 'PopupMenu1') and
    (IndexStr('Cerrar1', LosNombres) > IndexStr('Abrir1', LosNombres)) and Esta(W, 'Reciente1', 'TMenuItem', 'Abrir1') and
    Esta(W, 'Archivo1', 'TMenuItem', 'MainMenu1'), Dice([Copy(R, 1, 400), Copy(W, 1, 400)]));
  R := Dis('insert', W, Dic(['items', Lista([Obj(['classname', 'TPopupMenu', 'component', 'Menu2']),
    Obj(['classname', 'TMenuItem', 'component', 'Uno2', 'parent', 'Menu2', 'props', 'Caption=Uno']),
    Obj(['classname', 'TMenuItem', 'component', 'Raya2', 'parent', 'Menu2', 'props', 'Caption=-']),
    Obj(['classname', 'TMenuItem', 'component', 'Dos2', 'parent', 'Menu2', 'props', 'Caption=Dos'])])]));
  var T := Arbol(W);
  Check('D3 el menu y sus tres opciones en una llamada, en su orden', not Fallo(R) and
    Iguales(LosQue(T.Textos, function(const N: string): Boolean
begin
  Result := T[N]['padre'].Txt = 'Menu2';
end), ['Uno2', 'Raya2', 'Dos2']) and
    Todos(['Uno2', 'Raya2', 'Dos2'], function(const N: string): Boolean
begin
  Result := Campo(W, N, 'TMenuItem');
end), Dice([Copy(R, 1, 400)]));
  var Sobra73: string;
  var Sobra74: TJson;
  Pon_(Sobra73, Sobra74, W, 'TFDQuery', 'FDQuery1');
  Pon_(R, J, W, 'TStringField', 'FDQuery1NOMBRE', 'FDQuery1', 'FieldName=NOMBRE;Size=40');
  Check('D4 un campo en su consulta, con su FieldName', Esta(W, 'FDQuery1NOMBRE', 'TStringField', 'FDQuery1') and
    Arbol(W)['FDQuery1NOMBRE']['props'].Trae('FieldName = ''NOMBRE''') and
    Arbol(W)['FDQuery1NOMBRE']['props'].Trae('Size = 40') and Campo(W, 'FDQuery1NOMBRE', 'TStringField'),
    Dice([Copy(R, 1, 400), Copy(W, 1, 400)]));
  var Sobra75: string;
  var Sobra76: TJson;
  Pon_(Sobra75, Sobra76, W, 'TActionList', 'ActionList1');
  Pon_(R, J, W, 'TAction', 'Guardar1', 'ActionList1', 'Caption=Guardar');
  var Sobra77: string;
  var Sobra78: TJson;
  Pon_(Sobra77, Sobra78, W, 'TButton', 'Button1');
  var R2 := Dis('set', W, Dic(['component', 'Button1', 'prop', 'Action', 'value', 'Guardar1']));
  Check('D5 una accion en su lista, y un boton la usa', Esta(W, 'Guardar1', 'TAction', 'ActionList1') and
    Arbol(W)['Button1']['props'].Trae('Action = Guardar1'), Dice([Copy(R, 1, 400), Copy(R2, 1, 300)]));
  var Sobra79: string;
  var Sobra80: TJson;
  Pon_(Sobra79, Sobra80, W, 'TBindingsList', 'BindingsList1');
  Pon_(R, J, W, 'TLinkControlToField', 'Enlace1', 'BindingsList1');
  Check('D6 un enlace de LiveBindings en su lista', Esta(W, 'Enlace1', 'TLinkControlToField', 'BindingsList1') and
    Campo(W, 'Enlace1', 'TLinkControlToField'), Dice([Copy(R, 1, 400), Copy(W, 1, 400)]));
  // en una llamada
  // la clase, el nombre, el padre y las propiedades de cada pieza
  var Piezas: TArray<TArray<string>> := [['TPopupMenu', 'MT', '', '']];
  for var I := 1 to 5 do
    Piezas := Piezas + [['TMenuItem', Format('MT%d', [I]), 'MT', Format('Caption=Opcion %d', [I])]];
  Piezas := Piezas + [['TMenuItem', 'MT21', 'MT2', 'Caption=Dentro'], ['TButton', 'BT1', '', 'Caption=Uno;Left=40'],
    ['TTimer', 'RT', '', 'Interval=500'], ['TActionList', 'LT', '', ''], ['TAction', 'LT1', 'LT', 'Caption=Una'],
    ['TAction', 'LT2', 'LT', 'Caption=Otra'], ['TButton', 'BT2', '', 'Action=LT1;Left=80'], ['TFDQuery', 'QT', '', ''],
    ['TStringField', 'QTA', 'QT', 'FieldName=A;Size=10'], ['TIntegerField', 'QTB', 'QT', 'FieldName=B']];
  var Nada, Una, Todas: string;
  Crea(Nada, Una, 'project-vcl', 'Una');
  Crea(Nada, Todas, 'project-vcl', 'Todas');
  var EnUna: TArray<string> := nil;
  for var Pieza in Piezas do
  begin
    R := Pon_Todo(Una, Pieza[0], Pieza[1], Pieza[2], Pieza[3])[0];
    if Fallo(R) then
      Check('T1 (de una en una) ' + Pieza[1], False, Copy(R, 1, 300));
    var Suya := Dic(['classname', Pieza[0], 'component', Pieza[1]]);
    if Pieza[2] <> '' then
      Suya := Mas(Suya, ['parent', Pieza[2]]);
    if Pieza[3] <> '' then
      Suya := Mas(Suya, ['props', Pieza[3]]);
    EnUna := EnUna + [Suya.Txt];
  end;
  R := Dis('insert', Todas, Dic(['items', ListaJson(EnUna)]));
  var Pas := Cada(['Una', 'Todas'], function(Q: string): string
begin
  Result := TalCual(ChangeFileExt(IfThen(Q = 'Una', Una, Todas), '.pas')).Replace('Una', 'Todas');
end);
  Check('T1 en una llamada, lo mismo que de una en una', not Fallo(R) and
    (TalCual(Una) = TalCual(Todas)) and (Pas[0] = Pas[1]),
    Copy(R, 1, 400));
  var Botones: TArray<string> := nil;
  for var I := 0 to 7 do
  begin
    if I = 4 then
      Botones := Botones + ['{"classname":"TTimer","component":"RC"}'];
    Botones := Botones + [EnJson(Obj(['classname', 'TButton', 'component', Format('C%d', [I]), 'props',
      Format('Caption=C%d;Left=%d', [I, I * 30])]))];
  end;
  var Habia := PasadasDelAyudante(SRV_);
  R := Dis('insert', Todas, Dic(['items', ListaJson(Botones)]));
  var Cargas := PasadasDelAyudante(SRV_) - Habia;
  Check(Format('T2 ocho botones y un TTimer por medio, en %d cargas del form', [Cargas]), not Fallo(R) and (0 < Cargas) and
    (Cargas <= 12), Dice([Cargas, Copy(R, 1, 300)]));
  // mover
  Llama('delphi_edit', ['path', ChangeFileExt(W, '') + '.pas', 'insert', 'metodo', 'visibility', 'published', 'inclass',
    TRegEx.Match(TalCual(ChangeFileExt(W, '') + '.pas'), '(?m)^\s+(T\w+) = class\(TForm\)').Groups[1].Value, 'code',
    'procedure Abrir1Click(Sender: TObject);'#13#10'begin'#13#10'  Beep;'#13#10'end;'], 60);
  Dis('set', W, Dic(['component', 'Abrir1', 'prop', 'OnClick', 'value', 'Abrir1Click']));
  R := Dis('set', W, Dic(['component', 'Abrir1', 'parent', 'Menu2']));
  R2 := Dis('set', W, Dic(['component', 'Uno2', 'parent', 'Dos2']));
  T := Arbol(W);
  Check('M1 set parent= lleva una opcion a otro menu, con su evento y su hija, y otra dentro de otra', not Fallo(R) and
    not Fallo(R2) and (T['Abrir1']['padre'].Txt = 'Menu2') and
    T['Abrir1']['props'].Trae('OnClick = Abrir1Click') and (T['Reciente1']['padre'].Txt = 'Abrir1') and
    (T['Uno2']['padre'].Txt = 'Dos2'), Dice([Copy(R, 1, 400), Copy(R2, 1, 400)]));
  var Sobra81: string;
  var Sobra82: TJson;
  Pon_(Sobra81, Sobra82, W, 'TPanel', 'Panel0');
  var Sobra83: string;
  var Sobra84: TJson;
  Pon_(Sobra83, Sobra84, W, 'TTimer', 'Reloj1');
  var Raiz := Arbol(W).Textos[0];
  var Antes := TalCual(W);
  var Rs: TArray<string> := [Dis('set', W, Dic(['component', 'Abrir1', 'parent', 'Panel0'])),
    Dis('set', W, Dic(['component', 'Abrir1', 'parent', Raiz])), Dis('set', W, Dic(['component', 'Reloj1', 'parent', 'Menu2']))];
  Check('M2 ...y donde su clase no se queda se niega, y nada escrito',
    Todos(Rs, Rechazado) and (TalCual(W) = Antes),
    Dice([Copy(Junta(Rs), 1, 400), Copy(R, 1, 400)]));
  // lo que se niega
  var Sobra85: string;
  var Sobra86: TJson;
  Pon_(Sobra85, Sobra86, W, 'TPanel', 'Panel1');
  Antes := TalCual(W) + TalCual(ChangeFileExt(W, '.pas'));
  var Padres: TArray<string> := ['Panel1', 'PopupMenu1', 'PopupMenu1', 'FDQuery1'];
  Rs := [Pon_Todo(W, 'TMenuItem', 'NoVa', Padres[0])[0], Pon_Todo(W, 'TTimer', 'NoVa', Padres[1])[0],
    Pon_Todo(W, 'TStringField', 'NoVa', Padres[2])[0], Pon_Todo(W, 'TAction', 'NoVa', Padres[3])[0]];
  var LoDicen := True;
  for var I := 0 to 3 do
    LoDicen := LoDicen and Rechazado(Rs[I]) and Rs[I].Contains(Padres[I]);
  Check('R1 lo que ese padre no toma se niega, y nada escrito',
    LoDicen and
    (TalCual(W) + TalCual(ChangeFileExt(W, '.pas')) = Antes), Copy(Junta(Rs), 1, 400));
  var Nada1: TJson;
  Pon_(R, Nada1, W, 'TMenuItem', 'NoVa');
  Check('R2 sin parent= se niega y dice parent=', Abre(R, SR_DESIGNER_NO_VISUAL_DENTRO_FMT) and R.Contains('parent=') and
    (TalCual(W) + TalCual(ChangeFileExt(W, '.pas')) = Antes), Copy(R, 1, 400));
  // FMX
  var Sobra87: string;
  var Sobra88: TJson;
  Pon_(Sobra87, Sobra88, X, 'TRectangle', 'Rect1');
  Pon_(R, J, X, 'TFloatAnimation', 'Anima1', 'Rect1', 'PropertyName=Opacity;Duration=1;StopValue=0.5');
  Pon_(R2, Nada1, X, 'TShadowEffect', 'Sombra1', 'Rect1', 'Distance=5');
  Check('D7 FMX: una animacion y un efecto en su control', Esta(X, 'Anima1', 'TFloatAnimation', 'Rect1') and
    Arbol(X)['Anima1']['props'].Trae('PropertyName = ''Opacity''') and
    Esta(X, 'Sombra1', 'TShadowEffect', 'Rect1') and Campo(X, 'Anima1', 'TFloatAnimation') and
    Campo(X, 'Sombra1', 'TShadowEffect'), Dice([Copy(R, 1, 400), Copy(R2, 1, 400), Copy(X, 1, 400)]));
  var Sobra89: string;
  var Sobra90: TJson;
  Pon_(Sobra89, Sobra90, X, 'TFloatKeyAnimation', 'Claves1', 'Rect1', 'PropertyName=Opacity');
  R := Dis('set', X, Dic(['component', 'Claves1', 'prop', 'Keys', 'value', '''
    <
      item
      end
      item
        Key = 1.000000000000000000
        Value = 0.500000000000000000
      end>
    ''']));
  Check('D8 FMX: las Keys de una TFloatKeyAnimation, con set', Esta(X, 'Claves1', 'TFloatKeyAnimation', 'Rect1') and
    not Fallo(R) and Alguno(Arbol(X)['Claves1']['props'].Textos, function(const L: string): Boolean
begin
  Result := L.StartsWith('Value = 0.5');
end),
    Dice([Copy(R, 1, 400), Copy(X, 1, 400)]));
  var Sobra91: string;
  var Sobra92: TJson;
  Pon_(Sobra91, Sobra92, X, 'TMainMenu', 'MainMenu1');
  var Sobra93: string;
  var Sobra94: TJson;
  Pon_(Sobra93, Sobra94, X, 'TPopupMenu', 'PopupMenu1');
  Rs := [Pon_Todo(X, 'TMenuItem', 'Archivo1', 'MainMenu1', 'Text=Archivo1')[0], Pon_Todo(X, 'TMenuItem', 'Abrir1', 'Archivo1',
    'Text=Abrir1')[0], Pon_Todo(X, 'TMenuItem', 'Copiar1', 'PopupMenu1', 'Text=Copiar1')[0]];
  T := Arbol(X);
  Check('D9 FMX: un TMenuItem en un TMainMenu, en otro TMenuItem y en un TPopupMenu',
    Iguales(Cada(['Archivo1', 'Abrir1', 'Copiar1'], function(N: string): string
begin
  Result := T[N]['padre'].Txt;
end),
    ['MainMenu1', 'Archivo1', 'PopupMenu1']) and Todos(['Archivo1', 'Abrir1', 'Copiar1'], function(const N: string): Boolean
begin
  Result := Campo(X, N, 'TMenuItem');
end), Dice([Copy(R, 1, 400), Copy(Junta(Rs), 1, 400)]));
  Antes := TalCual(X);
  Rs := Cada(['MainMenu1', 'PopupMenu1', 'Anima1'], function(P: string): string
begin
  Result := Pon_Todo(X, 'TButton', 'NoVa', P)[0];
end);
  Check('R3 FMX: un boton en un menu o en una animacion se niega, y nada escrito', Todos(Rs, function(const R: string): Boolean
begin
  Result := Rechazado(R);
end) and (TalCual(X) = Antes), Junta(Cada(Rs, function(R: string): string
begin
  Result := Copy(R, 1, 200);
end)));
  // un data module y un form que hereda
  Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatos', 'project', VCL], 120);
  var M := Jaula + '\Ventana\UDatos.dfm';
  var Sobra95: string;
  var Sobra96: TJson;
  Pon_(Sobra95, Sobra96, M, 'TFDQuery', 'Consulta');
  Pon_(R, J, M, 'TIntegerField', 'ConsultaID', 'Consulta', 'FieldName=ID');
  Check('D10 un campo en la consulta de un data module', Esta(M, 'ConsultaID', 'TIntegerField', 'Consulta') and
    Campo(M, 'ConsultaID', 'TIntegerField'), Dice([Copy(R, 1, 400), Copy(M, 1, 400)]));
  var Clase := TRegEx.Match(TalCual(ChangeFileExt(W, '') + '.pas'), '(?m)^\s+(T\w+) = class\(TForm\)').Groups[1].Value;
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UHija', 'project', VCL, 'ancestor', Clase], 120);
  var H := Jaula + '\Ventana\UHija.dfm';
  Pon_(R, J, H, 'TMenuItem', 'DeLaHija1', 'PopupMenu1', 'Caption=Hija');
  Check('D11 en el menu que hereda, que aqui no tenia bloque', Esta(H, 'DeLaHija1', 'TMenuItem', 'PopupMenu1') and
    Campo(H, 'DeLaHija1', 'TMenuItem'), Dice([Copy(R, 1, 500), TalCual(H)]));
  // lo que queda
  Rs := Cada([W, X, M, H], function(F: string): string
begin
  Result := Dis('check-binding', F, Dic([]));
end);
  Check('B1 check-binding limpio', Todos(Rs, function(const R: string): Boolean
begin
  Result := TJson.De(R)['clean'].Si;
end), Junta(Cada(Rs, function(R: string): string
begin
  Result := Copy(R, 1, 300);
end)));
  var B := Cada([VCL, FMX], function(P: string): string
begin
  Result := Llama('delphi_build', ['project', P, 'platform', 'Win64', 'config', 'Debug'], 300);
end);
  Check('B2 los dos proyectos compilan', Todos(B, function(const XLeido: string): Boolean
begin
  Result := Compilo(XLeido);
end), Junta(Cada(B, function(XLeido: string): string
begin
  Result := Copy(XLeido, 1, 500);
end)));
  R := Dis('delete', W, Dic(['component', 'Cerrar1']));
  Check('B3 delete se lleva el de dentro y su campo', not Arbol(W).Trae('Cerrar1') and
    not Campo(W, 'Cerrar1', 'TMenuItem') and Arbol(W).Trae('Abrir1'), Copy(R, 1, 300));
end;

initialization
  Apunta('insert_dentro_139', 'insert dentro de otro componente (1.39)', TInsertDentro139);

end.
