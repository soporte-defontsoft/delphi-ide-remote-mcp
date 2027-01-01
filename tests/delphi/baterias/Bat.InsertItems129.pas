unit Bat.InsertItems129;

{ 1.29 (C4): delphi_designer insert items=[(classname, component, parent, props), ...] - varios insert en UNA
  escritura, todo o nada, cada uno como un insert suelto (sus jueces: el lector del IDE para lo puesto, el escritor
  para sus propiedades, el juez del orden para su sitio entre los hermanos; su campo y sus units) sobre lo que deja el
  anterior. Un informe del 7-nov: rehacer en FMX una pantalla de unos 150 controles a golpe de insert no era practicable
  y el agente escribio el .fmx a mano y los campos del .pas a mano. El limite de una llamada es el plazo del cliente
  (DSGN-185), que dice cuantos cupieron: medido el 7-nov, unos 2,5 s por control en produccion.

    I1 FMX: el lote deja el .fmx y el .pas IGUALES, byte a byte, que los mismos insert sueltos en un gemelo.
       ROJO contra 166bea8b (no habia items: 14 de 26 en rojo)
    I2 ...la respuesta: inserted con los tres, items en orden con su campo y DSGN-197; sin lint en un form limpio
    I2b el lint del lote es el del form escrito: un StyleLookup que ningun estilo define
    I3 VCL: lo mismo (el juez del orden escribe el TLabel delante del TButton), byte a byte
    I4 todo o nada: una entrada con una clase que no existe -> DSGN-196 nombra cual, y ni el .fmx ni el .pas cambian
    I5 el padre de una entrada es una de DESPUES: negada (aun no existe), nada escrito
    I6 dos entradas con el mismo nombre: la segunda negada, nada escrito
    I7 la forma: no es una lista, vacia, un campo que no existe (DSGN-195); items y classname a la vez (DSGN-198)
    I8 outsideParent dice los del lote que caen fuera de su padre (un layout para todos)
    (No se recorre aqui el plazo agotado - pide 50 s de jueces -: el fragmento de cuantos cupieron.)

  De tests\python\test_insert_items_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TInsertItems129 = class(TPrueba)
  strict private
    function Proyecto(const Nombre: string; const Kind: string): string;
    function BytesDe(const D: string; const Ext: string): string;
    function Lote(const Form: string; const Items: TArray<string>; const Kw: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TInsertItems129.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TInsertItems129.Proyecto(const Nombre: string; const Kind: string): string;
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', Kind, 'name', 'App', 'dir', D]);
  Check(Format('fixture: %s (%s)', [Nombre, Kind]), not Fallo(R), Copy(R, 1, 200));
  Result := D;
end;

function TInsertItems129.BytesDe(const D: string; const Ext: string): string;
begin
  Result := Crudo(D + '\' + 'UMain' + Ext);
end;


function TInsertItems129.Lote(const Form: string; const Items: TArray<string>; const Kw: array of const): string;
begin
  var A := Obj(['command', 'insert', 'path', Form, 'items', ListaJson(Items)]);
  Anade(A, Kw);
  Result := Llama('delphi_designer', A, 300);
end;

procedure TInsertItems129.Mide;
var
  It: string;
  R: string;
begin
  // el conversor: sin el estilo por defecto el juez de los lookups calla (I2b), como en un servidor sin el
  Arranca([], 600);
  var FMXItems: TArray<string> := [EnJson(Obj(['classname', 'TLayout', 'component', 'Campo1', 'props', 'Align=Top;Height=40'])),
    EnJson(Obj(['classname', 'TLabel', 'component', 'Etiqueta1', 'parent', 'Campo1', 'props', 'Text=''Nombre'';Align=Left'])),
    EnJson(Obj(['classname', 'TEdit', 'component', 'Edicion1', 'parent', 'Campo1', 'props', 'Align=Client']))];
  var VCLItems: TArray<string> := [EnJson(Obj(['classname', 'TPanel', 'component', 'Panel1', 'props', 'Align=alTop;Height=41'])),
    EnJson(Obj(['classname', 'TButton', 'component', 'Boton1', 'parent', 'Panel1', 'props', 'Caption=''OK'''])),
    EnJson(Obj(['classname', 'TLabel', 'component', 'Etiqueta1', 'parent', 'Panel1', 'props', 'Caption=''Nombre''']))];
  // I1, I2
  var A_2 := Proyecto('FmxSueltos', 'project-fmx');
  var B := Proyecto('FmxLote', 'project-fmx');
  for It in FMXItems do
  begin
    R := Llama('delphi_designer', Con(TJson.De(It), ['command', 'insert', 'path', A_2 + '\UMain.fmx']), 300);
    Check(Format('fixture: insert suelto de %s', [TJson.De(It)['component'].Txt]), not Fallo(R), Copy(R, 1, 200));
  end;
  R := Lote(B + '\UMain.fmx', FMXItems, []);
  var J := TJson.De(R);
  Check('I1 FMX: el lote deja el .fmx igual que los sueltos, byte a byte. ROJO contra 166bea8b', not Fallo(R) and
    (BytesDe(A_2, '.fmx') = BytesDe(B, '.fmx')), Copy(R, 1, 400));
  Check('I1 ...y el .pas (campos y units), igual', BytesDe(A_2, '.pas') = BytesDe(B, '.pas'),
    Dice([Cola(BytesDe(A_2, '.pas'), 300), Cola(BytesDe(B, '.pas'), 300)]));
  var Items := J['items'];
  Check('I2 la respuesta: inserted con los tres, items en orden con su campo y DSGN-197; sin lint en un form limpio, ' +
      'como el suelto', Iguales(J['inserted'].Textos, ['Campo1', 'Etiqueta1', 'Edicion1']) and
    Iguales(Cada(Items.Lista, function(const X: TJson): string
begin
  Result := X['inserted'].Txt;
end), ['Campo1', 'Etiqueta1', 'Edicion1']) and Todos(Items.Lista, function(const X: TJson): Boolean
begin
  Result := X['fieldAt'].Algo;
end) and not J.Trae('lint') and Abre(J['note'].Txt, SN_DESIGNER_ITEMS_FMT), Copy(R, 1, 600));
  R := Lote(B + '\UMain.fmx', [EnJson(Obj(['classname', 'TButton', 'component', 'BotonSinEstilo', 'parent', 'Campo1', 'props', 'StyleLookup=loteSinEstilo']))], []);
  var LintLote := TJson.De(R)['lint'].Txt;
  Check('I2b el lint del lote, el del form escrito: un StyleLookup que ningun estilo define (como L11 del suelto)',
    not Fallo(R) and Es(LintLote, SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT) and LintLote.Contains('loteSinEstilo'), Copy(R, 1, 600));
  // I3
  var C := Proyecto('VclSueltos', 'project-vcl');
  var D_2 := Proyecto('VclLote', 'project-vcl');
  for It in VCLItems do
  begin
    R := Llama('delphi_designer', Con(TJson.De(It), ['command', 'insert', 'path', C + '\UMain.dfm']), 300);
    Check(Format('fixture: insert suelto VCL de %s', [TJson.De(It)['component'].Txt]), not Fallo(R), Copy(R, 1, 200));
  end;
  R := Lote(D_2 + '\UMain.dfm', VCLItems, []);
  var ElTexto := SinMarca(DeUtf8(BytesDe(D_2, '.dfm')));
  Check('I3 VCL: el lote deja el .dfm y el .pas iguales que los sueltos, byte a byte', not Fallo(R) and
    (BytesDe(C, '.dfm') = BytesDe(D_2, '.dfm')) and (BytesDe(C, '.pas') = BytesDe(D_2, '.pas')), Copy(R, 1, 400));
  Check('I3 ...con el TLabel delante del TButton, como lo escribe el IDE', (0 <= ElTexto.IndexOf('Etiqueta1: TLabel')) and
    (ElTexto.IndexOf('Etiqueta1: TLabel') < ElTexto.IndexOf('Boton1: TButton')), Copy(ElTexto, 1, 600));
  // I4, I5, I6
  var FmxB := B + '\UMain.fmx';
  var Antes: TArray<string> := [BytesDe(B, '.fmx'), BytesDe(B, '.pas')];
  R := Lote(FmxB, [EnJson(Obj(['classname', 'TButton', 'component', 'BotonBueno', 'parent', 'Campo1'])),
    EnJson(Obj(['classname', 'TNoExisteNunca', 'component', 'Malo']))], []);
  Check('I4 todo o nada: la entrada 2 (clase que no existe) -> DSGN-196 nombra cual', Es(R, SR_DESIGNER_ITEMS_ENTRADA_FMT) and
    R.Contains('entry 2 of 2') and R.Contains('TNoExisteNunca'), Copy(R, 1, 400));
  Check('I4 ...y ni el .fmx ni el .pas cambian (tampoco la entrada 1)',
    Iguales([BytesDe(B, '.fmx'), BytesDe(B, '.pas')], Antes), Copy(R, 1, 200));
  R := Lote(FmxB, [EnJson(Obj(['classname', 'TButton', 'component', 'Hijo', 'parent', 'PadreDespues'])),
    EnJson(Obj(['classname', 'TLayout', 'component', 'PadreDespues']))], []);
  Check('I5 el padre es una entrada de DESPUES: la 1 negada, nada escrito', Es(R, SR_DESIGNER_ITEMS_ENTRADA_FMT) and
    R.Contains('entry 1 of 2') and Iguales([BytesDe(B, '.fmx'), BytesDe(B, '.pas')], Antes), Copy(R, 1, 400));
  R := Lote(FmxB, [EnJson(Obj(['classname', 'TButton', 'component', 'Gemelo'])),
    EnJson(Obj(['classname', 'TButton', 'component', 'Gemelo']))], []);
  Check('I6 dos con el mismo nombre: la 2 negada, nada escrito', Es(R, SR_DESIGNER_ITEMS_ENTRADA_FMT) and
    R.Contains('entry 2 of 2') and Iguales([BytesDe(B, '.fmx'), BytesDe(B, '.pas')], Antes), Copy(R, 1, 400));
  // I7
  R := Llama('delphi_designer', ['command', 'insert', 'path', FmxB, 'items', 'no es una lista'], 300);
  Check('I7 items que no es una lista: DSGN-195', Abre(R, SR_DESIGNER_ITEMS_FORMA_FMT), Copy(R, 1, 300));
  R := Lote(FmxB, nil, []);
  Check('I7 una lista vacia: DSGN-195', Abre(R, SR_DESIGNER_ITEMS_FORMA_FMT), Copy(R, 1, 300));
  R := Lote(FmxB, [EnJson(Obj(['classname', 'TButton', 'nombre', 'X']))], []);
  Check('I7 un campo que no existe: DSGN-195 lo nombra', Abre(R, SR_DESIGNER_ITEMS_FORMA_FMT) and R.Contains('nombre'),
    Copy(R, 1, 300));
  R := Lote(FmxB, [EnJson(Obj(['classname', 'TButton']))], ['classname', 'TButton']);
  Check('I7 items y classname a la vez: DSGN-198', Abre(R, SR_DESIGNER_ITEMS_Y_SUELTO), Copy(R, 1, 300));
  Check('I7 ...y nada escrito en todo esto', Iguales([BytesDe(B, '.fmx'), BytesDe(B, '.pas')], Antes));
  // I8
  R := Lote(D_2 + '\UMain.dfm', [EnJson(Obj(['classname', 'TButton', 'component', 'Dentro', 'parent', 'Panel1'])),
    EnJson(Obj(['classname', 'TButton', 'component', 'Fuera', 'parent', 'Panel1', 'props', 'Left=900']))], []);
  var Fuera := TJson.De(R)['outsideParent'].Txt;
  Check('I8 outsideParent dice los del lote que caen fuera de su padre', Fuera.Contains('Fuera') and
    not Fuera.Contains('Dentro'), Copy(R, 1, 500));
end;

initialization
  Apunta('insert_items_129', 'insert items (1.29, C4)', TInsertItems129);

end.
