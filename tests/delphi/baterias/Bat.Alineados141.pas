unit Bat.Alineados141;

{ 1.41: una lista de delphi_designer que coloca hermanos alineados, y una que mezcla textos con movimientos.

  Los alineados (informe de campo del 30-dic-2026): nueve botones Align=Left de una barra, cada uno con su Position.X, en
  UN insert items=, salian en otro orden, contestando OK. Uno alineado se recoloca con cada sitio que se le pone, y a los
  de alrededor con el: el tercero se comparaba con el segundo ya apretado, no con el sitio que pidio. En la VCL, igual, y
  en set items= tambien. Ahora se colocan todos a la vez por el sitio pedido, como los ordena la carga de un fichero.

  Los textos (informe del 28-dic): un Text o un StyleLookup entre movimientos mandaba la lista ENTERA de una en una, dos
  cargas del form por entrada: 25 entradas en un form de 270 controles, 14,8 s, y partida a mano, 2,0. Ahora va junta si
  los textos, ellos solos, no tocan nada mas que su linea, y eso se mide.

    A1 FMX, insert de nueve Align=Left con su sitio justo (0, 30, 64...): en el orden pedido, y cada uno en ese sitio
    A2 FMX, insert de cuatro, pedidos del ultimo al primero y con sitios cortos (30, 20, 10, 0): el orden de sus sitios
    A3 FMX, set de los sitios de cuatro que estan en orden, al reves
    A4 FMX, dos Align=Right: el de sitio menor, a la izquierda
    A5 FMX, control: Margins.Left no es un sitio (el orden sigue siendo el de los sitios)
    A6 FMX, insert de dos en una barra que ya tenia tres: el sitio de los de antes cuenta (segundo lector de la 1.41: uno
       viejo acababa entre los dos nuevos)
    A7 FMX, set que cambia el sitio de dos de esos cinco: los otros tres, donde estaban
    A8 FMX, Left, LeftTop y LeftCenter van en la misma fila: tambien en el orden de sus sitios
    B1, B2, B3, B6, B7 como A1, A2, A3, A6 y A7, en la VCL (alLeft, Left)
    B4 VCL, control: el ancho pedido a un alTop no se guarda, y con un boton anclado dentro la lista va de una en una (DSGN-221)
    T1 un Caption y un Left movido, en un panel con un anclado: juntas (DSGN-277), con el texto y el sitio pedidos
    T2 ...y el mismo form, byte a byte, que las mismas entradas de una en una
    T3 control: un Caption que SI mueve (una etiqueta con AutoSize): de una en una (DSGN-221), como siempre

  Rojo contra la 1.40.0: A1, A2, A3, A4, A5, A6, A7, A8, B1, B3, B6, B7, T1. (B2, no: alli salia bien de casualidad.)

  De tests\python\test_alineados_141.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  { Lo que cambia de un marco a otro }
  TMarco = record
    Nombre, Ext, X, Ancho, Izq, Arriba, Barra: string;
  end;

const
  FMX: TMarco = (Nombre: 'fmx'; Ext: '.fmx'; X: 'Position.X'; Ancho: 'Size.Width'; Izq: 'Left'; Arriba: 'Top'; Barra: 'TLayout');
  VCL: TMarco = (Nombre: 'vcl'; Ext: '.dfm'; X: 'Left'; Ancho: 'Width'; Izq: 'alLeft'; Arriba: 'alTop'; Barra: 'TPanel');
  LOS_SITIOS: array [0 .. 8] of Integer = (0, 30, 64, 178, 208, 252, 286, 346, 392);
  LOS_ANCHOS: array [0 .. 8] of Integer = (30, 34, 114, 30, 44, 34, 60, 46, 50);

type
  TAlineados141 = class(TPrueba)
  strict private
    FMarco: TMarco;
    FForm: string;
    function Disena(const AOrden: string; const AItems: TArray<TJSONValue>): string;
    procedure Proyecto(const AMarco: TMarco; const ANombre: string);
    function Pieza(const AClase, ANombre, APadre, AProps: string): TJSONObject;
    function Barra(const ANombre: string): TJSONObject;
    function Boton(const ANombre, APadre: string; ASitio, AAncho: Integer; const AAlign: string = ''; const AMas: string = ''): TJSONObject;
    function Pon(const ANombre, AProp, AValor: string): TJSONObject;
    function Sitios(const ANombres: TArray<string>): TArray<Double>;
    function EnOrden(const ANombres: TArray<string>): Boolean;
    function Dichos(const ANombres: TArray<string>; const AResp: string): string;
    procedure LosAlineados(const ALetra: string);
    procedure LosDeFmx;
    procedure LaMezcla;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TAlineados141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TAlineados141.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TAlineados141.Disena(const AOrden: string; const AItems: TArray<TJSONValue>): string;
begin
  var Items := TJSONArray.Create;
  for var Uno in AItems do
    Items.AddElement(Uno);
  Result := Llama('delphi_designer', ['command', AOrden, 'path', FForm, 'items', Items], 300);
end;

procedure TAlineados141.Proyecto(const AMarco: TMarco; const ANombre: string);
begin
  FMarco := AMarco;
  var Donde := Jaula + '\' + ANombre;
  var R := Llama('delphi_create', ['kind', 'project-' + AMarco.Nombre, 'name', 'App', 'dir', Donde]);
  FForm := Donde + '\UMain' + AMarco.Ext;
  Check(Format('fixture: el proyecto %s nace', [ANombre]), not Fallo(R) and Existe(FForm), Copy(R, 1, 300));
end;

function TAlineados141.Pieza(const AClase, ANombre, APadre, AProps: string): TJSONObject;
begin
  if APadre = '' then
    Result := Obj(['classname', AClase, 'component', ANombre, 'props', AProps])
  else
    Result := Obj(['classname', AClase, 'component', ANombre, 'parent', APadre, 'props', AProps]);
end;

function TAlineados141.Barra(const ANombre: string): TJSONObject;
begin
  Result := Pieza(FMarco.Barra, ANombre, '', 'Align=' + FMarco.Arriba);
end;

function TAlineados141.Boton(const ANombre, APadre: string; ASitio, AAncho: Integer; const AAlign, AMas: string): TJSONObject;
begin
  var Align := AAlign;
  if Align = '' then
    Align := FMarco.Izq;
  Result := Pieza('TButton', ANombre, APadre, Format('Align=%s;%s=%d;%s=%d%s', [Align, FMarco.X, ASitio, FMarco.Ancho, AAncho, AMas]));
end;

function TAlineados141.Pon(const ANombre, AProp, AValor: string): TJSONObject;
begin
  Result := Obj(['component', ANombre, 'prop', AProp, 'value', AValor]);
end;

{ El sitio en X de esos componentes, segun el fichero; -1, uno que no esta. }
function TAlineados141.Sitios(const ANombres: TArray<string>): TArray<Double>;
begin
  Result := nil;
  var T := TalCual(FForm);
  for var N in ANombres do
  begin
    var Sitio: Double := -1;
    var O := TRegEx.Match(T, 'object ' + N + ': \w+\r?\n((?:\s+[\w.]+ = [^\r\n]*\r?\n)*)');
    if O.Success then
    begin
      Sitio := 0;
      var V := TRegEx.Match(O.Groups[1].Value, '^\s+' + TRegEx.Escape(FMarco.X) + ' = (-?[\d.]+)', [roMultiLine]);
      if V.Success then
        Sitio := StrToFloat(V.Groups[1].Value, TFormatSettings.Invariant);
    end;
    Result := Result + [Sitio];
  end;
end;

{ Si de izquierda a derecha van en ese orden, sin dos en el mismo sitio. }
function TAlineados141.EnOrden(const ANombres: TArray<string>): Boolean;
begin
  var V := Sitios(ANombres);
  Result := V[0] >= 0;
  for var I := 1 to High(V) do
    Result := Result and (V[I] > V[I - 1]);
end;

function TAlineados141.Dichos(const ANombres: TArray<string>; const AResp: string): string;
begin
  Result := '';
  for var V in Sitios(ANombres) do
    Result := Result + Format('%.0f ', [V]);
  Result := Result + Copy(AResp, 1, 300);
end;

procedure TAlineados141.LosAlineados(const ALetra: string);
begin
  var Nueve: TArray<string> := [];
  var Items: TArray<TJSONValue> := [Barra('Barra')];
  for var K := 0 to 8 do
  begin
    Nueve := Nueve + ['b' + K.ToString];
    Items := Items + [Boton(Nueve[K], 'Barra', LOS_SITIOS[K], LOS_ANCHOS[K])];
  end;
  var R := Disena('insert', Items);
  // (en la VCL, el borde del panel: un pixel)
  var EnElSuyo := True;
  var V := Sitios(Nueve);
  for var K := 0 to 8 do
    EnElSuyo := EnElSuyo and (V[K] - LOS_SITIOS[K] >= 0) and (V[K] - LOS_SITIOS[K] <= 1);
  Check(Format('%s1 %s, insert de nueve alineados a la izquierda: en el orden de sus sitios, y en ellos', [ALetra, FMarco.Nombre]),
    not Fallo(R) and EnOrden(Nueve) and EnElSuyo, Dichos(Nueve, R));
  var Cortos: TArray<string> := ['c0', 'c1', 'c2', 'c3'];
  Items := [Barra('Otra')];
  for var K := 3 downto 0 do
    Items := Items + [Boton(Cortos[K], 'Otra', 10 * K, 50)];
  R := Disena('insert', Items);
  Check(Format('%s2 %s, insert de cuatro, del ultimo al primero y con sitios cortos: el orden de sus sitios', [ALetra, FMarco.Nombre]),
    not Fallo(R) and EnOrden(Cortos), Dichos(Cortos, R));
  // con el Align lo ultimo: asi quedaban en su orden tambien en la 1.40
  var Puestos: TArray<string> := ['p0', 'p1', 'p2', 'p3'];
  Items := [Barra('Quinta')];
  for var K := 0 to 3 do
    Items := Items + [Pieza('TButton', Puestos[K], 'Quinta', Format('%s=%d;%s=50;Align=%s', [FMarco.X, 50 * K, FMarco.Ancho, FMarco.Izq]))];
  R := Disena('insert', Items);
  Check('fixture: cuatro alineados, en su orden', not Fallo(R) and EnOrden(Puestos), Dichos(Puestos, R));
  Items := [];
  for var K := 0 to 3 do
    Items := Items + [Pon(Puestos[K], FMarco.X, IntToStr(30 - 10 * K))];
  R := Disena('set', Items);
  Check(Format('%s3 %s, set de sus sitios al reves de como estan: el orden pedido', [ALetra, FMarco.Nombre]),
    not Fallo(R) and EnOrden(['p3', 'p2', 'p1', 'p0']), Dichos(Puestos, R));
  var Cinco: TArray<string> := ['v0', 'v1', 'v2', 'n0', 'n1'];
  Items := [Barra('Sexta')];
  for var K := 0 to 2 do
    Items := Items + [Pieza('TButton', Cinco[K], 'Sexta', Format('%s=%d;%s=50;Align=%s', [FMarco.X, 50 * K, FMarco.Ancho, FMarco.Izq]))];
  R := Disena('insert', Items);
  Check('fixture: tres en la barra', not Fallo(R) and EnOrden(['v0', 'v1', 'v2']), Dichos(['v0', 'v1', 'v2'], R));
  R := Disena('insert', [Boton('n0', 'Sexta', 150, 50), Boton('n1', 'Sexta', 200, 50)]);
  Check(Format('%s6 %s, insert de dos en una barra que ya tenia tres: los cinco, en el orden de sus sitios', [ALetra, FMarco.Nombre]),
    not Fallo(R) and EnOrden(Cinco), Dichos(Cinco, R));
  R := Disena('set', [Pon('v1', FMarco.X, '150'), Pon('n0', FMarco.X, '50')]);
  Check(Format('%s7 %s, set que cambia el sitio de dos de los cinco: los otros tres, donde estaban', [ALetra, FMarco.Nombre]),
    not Fallo(R) and EnOrden(['v0', 'n0', 'v2', 'v1', 'n1']), Dichos(Cinco, R));
end;

procedure TAlineados141.LosDeFmx;
begin
  var R := Disena('insert', [Barra('Tercera'), Boton('d0', 'Tercera', 100, 80, 'Right'), Boton('d1', 'Tercera', 300, 80, 'Right')]);
  Check('A4 fmx, dos alineados a la derecha: el de sitio menor, a la izquierda', not Fallo(R) and EnOrden(['d0', 'd1']),
    Dichos(['d0', 'd1'], R));
  R := Disena('insert', [Barra('Cuarta'), Boton('e0', 'Cuarta', 0, 50, '', ';Margins.Left=30'),
    Boton('e1', 'Cuarta', 10, 50, '', ';Margins.Left=20'), Boton('e2', 'Cuarta', 20, 50, '', ';Margins.Left=10')]);
  Check('A5 fmx, control: Margins.Left no es un sitio', not Fallo(R) and EnOrden(['e0', 'e1', 'e2']) and
    TalCual(FForm).Contains('Margins.Left = 30'), Dichos(['e0', 'e1', 'e2'], R));
  R := Disena('insert', [Barra('Septima'), Boton('f0', 'Septima', 0, 40, 'Left'), Boton('f1', 'Septima', 40, 40, 'LeftTop'),
    Boton('f2', 'Septima', 80, 40, 'Left'), Boton('f3', 'Septima', 120, 40, 'LeftCenter'), Boton('f4', 'Septima', 160, 40, 'Left')]);
  Check('A8 fmx, Left, LeftTop y LeftCenter en la misma fila: en el orden de sus sitios', not Fallo(R) and
    EnOrden(['f0', 'f1', 'f2', 'f3', 'f4']), Dichos(['f0', 'f1', 'f2', 'f3', 'f4'], R));
end;

procedure TAlineados141.LaMezcla;
begin
  // un panel ALTO con un anclado a la derecha dentro
  Proyecto(VCL, 'mezcla');
  var R := Disena('insert', [Pieza('TPanel', 'Alto', '', 'Align=alTop;Height=60'),
    Pieza('TButton', 'Anclado', 'Alto', 'Left=400;Top=10;Anchors=[akTop,akRight]'),
    Pieza('TPanel', 'Caja', '', 'Left=20;Top=100;Width=300;Height=80'),
    Pieza('TButton', 'Dentro', 'Caja', 'Left=200;Top=10;Anchors=[akTop,akRight]'),
    Pieza('TButton', 'Suelto', '', 'Left=20;Top=200'), Pieza('TLabel', 'Etiqueta', '', 'Left=20;Top=250')]);
  Check('fixture: el form de la mezcla', not Fallo(R), Copy(R, 1, 300));
  R := Disena('set', [Pon('Alto', 'Width', '300'), Pon('Suelto', 'Left', '30')]);
  Check('B4 vcl, control: un ancho que su Align no guarda, y uno que se mueve por el: de una en una',
    Es(R, SN_DESIGNER_SET_ITEMS_FMT) and (Sitios(['Anclado'])[0] = 400), Dichos(['Anclado'], Copy(R, Length(R) - 700, 700)));
  var Juntas := FForm;
  var DeUnaEnUna := ExtractFilePath(FForm) + 'UOtro.dfm';
  CopiaFichero(Juntas, DeUnaEnUna);
  CopiaFichero(ChangeFileExt(Juntas, '.pas'), ChangeFileExt(DeUnaEnUna, '.pas'));
  R := Disena('set', [Pon('Caja', 'Width', '360'), Pon('Suelto', 'Caption', '''Hola'''), Pon('Suelto', 'Left', '44')]);
  Check('T1 un texto entre movimientos: juntas, con el texto, el sitio y lo que movio el panel',
    Es(R, SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT) and TalCual(Juntas).Contains('Caption = ''Hola''') and
    (Sitios(['Suelto'])[0] = 44) and (Sitios(['Dentro'])[0] = 260), Dichos(['Suelto', 'Dentro'], Copy(R, Length(R) - 700, 700)));
  var Entradas: TArray<TArray<string>> := [['Caja', 'Width', '360'], ['Suelto', 'Caption', '''Hola'''], ['Suelto', 'Left', '44']];
  for var E in Entradas do
  begin
    R := Llama('delphi_designer', ['command', 'set', 'path', DeUnaEnUna, 'component', E[0], 'prop', E[1], 'value', E[2]], 300);
    Check(Format('fixture: %s.%s, suelta', [E[0], E[1]]), not Fallo(R), Copy(R, 1, 300));
  end;
  Check('T2 ...y el form, byte a byte, el de las mismas entradas de una en una', (BytesDe(Juntas) <> '') and
    (BytesDe(Juntas) = BytesDe(DeUnaEnUna)), Juntas + ' ' + DeUnaEnUna);
  R := Disena('set', [Pon('Etiqueta', 'Caption', '''Una etiqueta mucho mas larga'''), Pon('Caja', 'Width', '300')]);
  Check('T3 control: un texto que mueve (AutoSize): de una en una, y la nota dice cual es', Es(R, SN_DESIGNER_SET_ITEMS_FMT) and
    TJson.De(R)['note'].Txt.Contains('Etiqueta.Caption') and
    (Sitios(['Dentro'])[0] = 200), Dichos(['Dentro'], Copy(R, Length(R) - 700, 700)));
end;

procedure TAlineados141.Mide;
begin
  Arranca([], 300);
  Proyecto(FMX, 'de_fmx');
  LosAlineados('A');
  LosDeFmx;
  Proyecto(VCL, 'de_vcl');
  LosAlineados('B');
  LaMezcla;
end;

initialization
  Apunta('alineados_141', 'alineados y mezcla 1.41', TAlineados141);

end.
