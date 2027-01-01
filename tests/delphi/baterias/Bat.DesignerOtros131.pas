unit Bat.DesignerOtros131;

{ delphi_designer escribe lo que un cambio hace en OTROS componentes, como el IDE (1.31).

  Cuatro informes de campo del 3-dic-2026 (un agente FMX, tres pantallas enteras con el disenador):

  - set Width de un padre no movia a sus hijos anclados: el IDE aplica lo puesto sobre el form YA cargado y la
    clase hace lo suyo (un hijo con akLeft y akRight crece con su padre; uno con akRight solo, se mueve). El juez ya lo
    hacia asi y escribia el form entero, pero de el solo se tomaba el bloque del tocado. Medido con el ayudante FMX:
    Tarjeta.Width 300 -> 400 lleva Botones (akLeft, akRight) de 276 a 376 y Derecha (akRight) de X 200 a 300.
    Ahora se escribe lo que el juez escribe distinto CON el cambio y SIN el (LoQueHizoEnOtros), en othersWritten.
  - insert de un TTabControl con sus TTabItem lo dejaba en TabIndex -1 y el preview no ensenaba ninguna pestana: FMX
    solo activa un TTabItem que entra fuera de la lectura (TTabControl.AddOrInsertObject en csDesigning: activa EL
    SOLTADO, no el primero). El juez suelta ahora el nuevo en su padre como el disenador (FormRender.Fmx).
  - set parent= conservaba la sangria vieja de un bloque sangrado a mano fuera de su nivel (un form heredado aplanado
    con delphi_edit): el desplazamiento salia del nivel del bloque, no de su sangria real (reproducido: 18 espacios
    en un padre de nivel 1, donde el IDE escribe 4).
  - set de una referencia a un componente del ANCESTRO de una form heredada daba DSGN-098 ("no hay ese componente"):
    set solo miraba el texto propio; el IDE lo ofrece. Ahora pregunta al lector del IDE, que carga la cadena.

    A1 FMX set Width de un padre: el hijo con akLeft+akRight crece con el (ROJO contra 1.30.1)
    A2 ...el hijo con akRight se mueve (ROJO contra 1.30.1)
    A3 ...y la respuesta lo dice: othersWritten y DSGN-207 (ROJO contra 1.30.1)
    A4 (guarda) el hijo sin anclas a la derecha no se toca, ni la form (la raiz)
    A5 (guarda) un set que no cambia el tamano no escribe nada en otros
    V1 VCL set Width de un padre: el hijo anclado a los dos lados crece con el (ROJO contra 1.30.1)
    V2 (revisor del paisaje de la 1.31) VCL a 120 PPI, insert de un alTop junto a un alClient: lo que othersWritten
       escribe del vecino casa con el layout. El SIN de insert era el juez de propiedades, que escala el nuevo al PPI
       y no carga igual que el del orden: escribia Top = 41 con el panel a 51. ROJO contra la 1.31.0 de antes
    V3 (1.32) VCL a 96 PPI, insert de un alTop junto a un alClient: el vecino se escribe realineado, donde lo pone el
       layout (ROJO contra la 1.31: el SIN era el mismo texto ya con el soltado, que realineaba igual)
    V4 ...y la respuesta lo dice en othersWritten
    V5 ...y los Explicit* del vecino son los de su CARGA, como los guarda el IDE: lo que cargo donde difiere de lo
       nuevo, y fuera los demas (K13 del cierre de la 1.32.0, medido en el IDE; la teoria del 6-dic - se quedan los
       del fichero - era falsa)
    V6 (regla 7, el helper que comparte set) set Height del alTop: el vecino le sigue, con los Explicit* de su carga
    K13 el MISMO form y el MISMO gesto que David hizo en el IDE (7-dic): el bloque del vecino, linea a linea, el que
       guardo el IDE (ROJO contra la regla de presencia: dejaba los cuatro Explicit* del fichero)
    K13e el vecino realineado conserva su evento y su referencia de otro modulo, que el juez no escribe porque no
       pudo aplicarlos (ROJO contra la candidata del 7-dic: othersRemoved "Memo1: OnChange")
    V7 insert de un TLabel alBottom, sin TabOrder: el vecino se realinea tambien (el CON era solo con pestana)
    V8 set parent= del alTop a otro panel: el vecino vuelve arriba
    V9 (revisor 1.31.1) set del alTop junto a un alClient escrito a mano sin Top/Height: recibe los suyos
    V10 (revisor 1.31.1) tanda con un frame del proyecto y un alTop: el alClient se realinea, el frame no recibe nada
    T1 insert items de un TTabControl con dos TTabItem: queda activa la ultima soltada, como en el IDE (ROJO)
    T2 ...y el TTabControl, que es de la misma tanda, no sale como otro componente tocado (desde la 1.38 la tanda va en
       una carga, y othersWritten es lo de FUERA de ella; antes lo decia el item de la segunda pestana)
    T3 insert de uno mas en el mismo TTabControl: pasa a ser la activa (ROJO)
    T4 set parent= de un TTabItem a otro TTabControl: pasa a ser la activa de su padre nuevo (ROJO)
    T5 (P9) el bloque de la pestana activa lleva IsSelected = True, y la de antes False (ROJO contra 1.31.0)
    T6 (K11 del cierre de la 1.32.0) insert de un TTabItem con el TabOrder que pone el agente: se suelta como en el
       IDE y pasa a ser la activa (ROJO contra la 1.31.0: sin --dropped, ni TabIndex ni IsSelected). El ayudante suelta
       ANTES de aplicar lo puesto, como el disenador y luego el Inspector
    C1 info de una clase con su unidad delante, como la escribe Pascal (FMX.Grid.TColumn): la de esa unidad
       (ROJO contra 1.30.1: DSGN-015; informe de campo, Tee.Grid.Columns.TColumn ambigua)
    C2 (guarda) una que esa unidad no declara: DSGN-015
    C4 (K16 del cierre de la 1.32.0) info e insert de Vcl.Foo.TButton: DSGN-218 con la unidad que la declara (ROJO
       contra la 1.31.0: DSGN-015, "un typo")
    C3 (revisor del paisaje de la 1.31) una clase ANIDADA (TGridPanelLayout.TColumnCollection, como la nombra la
       tabla y la pide DSGN-155) se encuentra, y con su unidad delante tambien (C3b): cada punto se prueba como
       frontera unidad/clase contra la tabla. ROJO contra la 1.31.0 de antes del revisor (partia por el ultimo)
    R1 set parent= de un bloque sangrado a mano: queda a la sangria de su nuevo nivel (ROJO contra 1.30.1)
    H1 set de una referencia a un componente del ancestro: se escribe (ROJO contra 1.30.1: DSGN-098)
    H2 (guarda) una que no esta ni en el ancestro: DSGN-098, nada escrito
    H3 una del ancestro de otro tipo: la negativa del TIPO, no la de que no esta (ROJO contra 1.30.1)
    E1 (revisor del paisaje de la 1.31.1, A4) set de una que no es de sitio en un form guardado por el IDE (el
       DBNavigator alBottom con ExplicitLeft = -2 de los Samples): las Explicit* que la carga quita del bloque PROPIO
       salen enteras en loadRemoved con DSGN-203, no mezcladas. El IDE hace lo mismo al guardar (medido en un guardado
       real: quito ExplicitLeft/Top de un panel al cambiarle ImageName): el contrato es D28 de la 1.29.3
    B1 (K15 del cierre de la 1.32.0) delete de la TAction de un boton: el boton se queda el Caption y el Hint que le
       daba, como en el IDE (su Notification opRemove: Action := nil, y el texto ya no viene de la accion), y la
       respuesta lo dice en othersWritten. ROJO contra la 1.31.0: se quitaba la linea Action = y el boton se quedaba
       sin texto
    B2 (guarda, regla 7) delete de uno al que nadie nombra: el form es el de antes sin su bloque, nada en otros
    B3 delete de un alTop: el de debajo sube y el alClient crece, como en el IDE (ROJO contra la 1.31.0)
    S14 (cierre de la 1.32.0) un .dfm sin objeto: tree, get, layout, layout component=, set, insert y delete dan LA
       misma respuesta, DSGN-014 (ROJO contra la 1.31.0: layout DSGN-031, la de check-binding, y tree un root null)
    S14b ...y DSGN-014 dice el paso siguiente (papelera, delphi_upload, delphi_create); T6b el insert no dice
       "previous" de un componente nuevo (los dos, de la prueba de cliente de Haiku del 7-dic)

  De tests\python\test_designer_otros_131.py. }

interface

implementation

uses
  System.SysUtils, System.Math, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TDesignerOtros131 = class(TPrueba)
  strict private
    Blo: TArray<string>;
    function D(const Kw: array of const): string;
    function Bloque(const Fichero: string; const Nombre: string): TArray<string>;
    function Otros(const R: string): TJson;
    function ExplicitosDeLaCarga(const Antes: TArray<string>; const Despues: TArray<string>): TArray<string>;
    function LeeBom(const Ruta: string): string;
    procedure EscribeBom(const Ruta: string; const ElTexto: string);
    function Valor(const Blo: TArray<string>; const P: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerOtros131.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerOtros131.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ Las lineas del bloque de nombre (su cabecera, lo de dentro y su end), tal cual. }
function TDesignerOtros131.Bloque(const Fichero: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := Lineas(TalCual(Fichero));
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    var TLeido := L.Trim;
    // un frame en linea se escribe 'inline' (V10 mira el bloque de Marco1: revisor de baterias de la 1.31.1)
    if TLeido.StartsWith('object ' + Nombre + ':') or TLeido.StartsWith('inherited ' + Nombre + ':') or
      TLeido.StartsWith('inline ' + Nombre + ':') then
    begin
      var Sangria_ := Length(L) - Length(L.TrimLeft);
      var Res: TArray<string> := [L];
      for var MLeido in Copy(LasLineas, I + 1, MaxInt) do
      begin
        Res := Res + [MLeido];
        if (MLeido.Trim = 'end') and (Length(MLeido) - Length(MLeido.TrimLeft) = Sangria_) then
          Break;
      end;
      Exit(Res);
    end;
  end;
  Result := nil;
end;

function TDesignerOtros131.Otros(const R: string): TJson;
begin
  Result := TJson.De(R)['othersWritten'];
end;

{ Los Explicit* que el IDE guarda de un control que el gesto REALINEA (K13, medido en el IDE el 7-dic-2026): al cargar, su explicito pasa a ser lo cargado (los Explicit* del fichero se pierden) y el realineado no lo toca (csAligning); el escritor pone los que difieren de lo nuevo. antes/despues: su bloque, lineas sin sangria. }
function TDesignerOtros131.ExplicitosDeLaCarga(const Antes: TArray<string>; const Despues: TArray<string>): TArray<string>;
begin
  Result := Cada(LosQue(['Left', 'Top', 'Width', 'Height'], function(const P: string): Boolean
begin
  Result := (Valor(Antes, P) <> Valor(Despues, P));
end), function(P: string): string
begin
  Result := Format('Explicit%s = %s', [P, Valor(Antes, P)]);
end);
end;

function TDesignerOtros131.LeeBom(const Ruta: string): string;
begin
  Exit(TalCual(Ruta));
end;

procedure TDesignerOtros131.EscribeBom(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, #$EF#$BB#$BF + AUtf8(ElTexto));
end;

{ Lo que dice de esa propiedad un bloque; '' si no la lleva. }
function Trozo(const ABloque: TArray<string>; const APropiedad: string): string;
begin
  Result := '';
  for var L in ABloque do
    if L.StartsWith(APropiedad + ' =') then
      Exit(EnDos(L, '=')[1].Trim);
end;

{ La primera linea, desde esa, que dice eso. }
function SigueEn(const ALineas: TArray<string>; ADesde: Integer; const AQue: string): Integer;
begin
  for Result := ADesde to High(ALineas) do
    if ALineas[Result].Trim = AQue then
      Exit;
  Result := Length(ALineas);
end;

function TDesignerOtros131.Valor(const Blo: TArray<string>; const P: string): string;
begin
  Result := Trozo(Blo, P);
end;

procedure TDesignerOtros131.Mide;
begin
  var FMX := Jaula + '\fmx';
  var VCL := Jaula + '\vcl';
  var HER := Jaula + '\her';
  for var C in [FMX, VCL, HER] do
    CreaCarpeta(C);
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  // FMX: anclas
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Ot', 'dir', FMX]);
  var F := Ficheros(FMX, '*.fmx')[0];
  var R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Tarjeta', 'props', 'Position.X=12;Position.Y=12;Width=300;Height=200']),
    Obj(['classname', 'TPanel', 'component', 'Botones', 'parent', 'Tarjeta', 'props',
    'Position.X=12;Position.Y=150;Width=276;Height=40;Anchors=[akLeft, akTop, akRight]']),
    Obj(['classname', 'TButton', 'component', 'Derecha', 'parent', 'Tarjeta', 'props',
    'Position.X=200;Position.Y=10;Anchors=[akTop, akRight]']),
    Obj(['classname', 'TButton', 'component', 'Quieto', 'parent', 'Tarjeta', 'props', 'Position.X=20;Position.Y=60'])])]);
  Check('fixture: tarjeta con hijos anclados', not Fallo(R) and (Bloque(F, 'Botones') <> nil), Copy(R, 1, 300));
  var Cabecera := Copy(Lineas(TalCual(F)), 0, 4);
  R := D(['command', 'set', 'path', F, 'component', 'Tarjeta', 'prop', 'Width', 'value', '400']);
  Check('A1 FMX set Width de un padre: el hijo con akLeft+akRight crece con el (ROJO contra 1.30.1)', not Fallo(R) and
    Alguno(Bloque(F, 'Botones'), function(const L: string): Boolean
begin
  Result := L.Contains('Size.Width = 376.0');
end), Dice([Copy(R, 1, 300), Junta(Bloque(F, 'Botones'))]));
  Check('A2 ...el hijo con akRight se mueve (ROJO contra 1.30.1)',
    Alguno(Bloque(F, 'Derecha'), function(const L: string): Boolean
begin
  Result := L.Contains('Position.X = 300.0');
end), Junta(Bloque(F, 'Derecha')));
  var O := Otros(R);
  Check('A3 ...y la respuesta lo dice: othersWritten y DSGN-207 (ROJO contra 1.30.1)',
    Alguno(O.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Botones: Size.Width = 376');
end) and Alguno(O.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Derecha: Position.X = 300');
end) and Es(R, SN_DESIGNER_EN_OTROS), Copy(R, 1, 600));
  Check('A4 (guarda) el hijo sin anclas a la derecha no se toca, ni la form (la raiz)',
    Alguno(Bloque(F, 'Quieto'), function(const L: string): Boolean
begin
  Result := L.Contains('Position.X = 20.0');
end) and not Alguno(O.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Quieto');
end) and Iguales(Copy(Lineas(TalCual(F)), 0, 4), Cabecera), Dice([Junta(Bloque(F, 'Quieto')), O.Txt]));
  R := D(['command', 'set', 'path', F, 'component', 'Tarjeta', 'prop', 'Opacity', 'value', '0.9']);
  Check('A5 (guarda) un set que no cambia el tamano no escribe nada en otros', not Fallo(R) and not Otros(R).Algo,
    Copy(R, 1, 400));
  // VCL: anclas
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ov', 'dir', VCL]);
  var V := Ficheros(VCL, '*.dfm')[0];
  R := D(['command', 'insert', 'path', V, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'PanelV', 'props', 'Left=8;Top=8;Width=300;Height=200']),
    Obj(['classname', 'TPanel', 'component', 'BarraV', 'parent', 'PanelV', 'props',
    'Left=12;Top=150;Width=276;Height=40;Anchors=[akLeft, akTop, akRight]'])])]);
  Check('fixture: panel VCL con hijo anclado', not Fallo(R) and (Bloque(V, 'BarraV') <> nil), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', V, 'component', 'PanelV', 'prop', 'Width', 'value', '400']);
  Check('V1 VCL set Width de un padre: el hijo anclado a los dos lados crece con el (ROJO contra 1.30.1)', not Fallo(R) and
    Alguno(Bloque(V, 'BarraV'), function(const L: string): Boolean
begin
  Result := (L.Trim = 'Width = 376');
end), Dice([Copy(R, 1, 400), Junta(Bloque(V, 'BarraV'))]));
  // V3 (1.32): a 96 PPI, el vecino alClient de un insert alTop se escribe REALINEADO, como lo guarda el IDE. El juez SI
  // realinea; el SIN de insert era el mismo texto YA con el soltado, que realineaba igual, y la diferencia no lo veia: lo
  // dejaba con su Top/Height viejos, 0/420 con el layout a 41/379 (Luna sobre la 1.31; medido el 5/6-dic-2026, sonda_orden).
  // Ahora el SIN es el form de ANTES del gesto. Un form propio: V2 cambia el PPI de V
  var VA := VCL + '_96';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Oa', 'dir', VA]);
  var W := Ficheros(VA, '*.dfm')[0];
  R := D(['command', 'insert', 'path', W, 'classname', 'TPanel', 'component', 'CuerpoA', 'props', 'Align=alClient']);
  Check('fixture: un TPanel alClient en un form VCL a 96 PPI', not Fallo(R) and (Bloque(W, 'CuerpoA') <> nil), Copy(R, 1, 300));
  var Antes := Cada(Bloque(W, 'CuerpoA'), function(L: string): string
begin
  Result := L.Trim;
end);
  R := D(['command', 'insert', 'path', W, 'classname', 'TPanel', 'component', 'CabeceraA', 'props', 'Align=alTop;Height=41']);
  var Lay := PorClave(TJson.De(D(['command', 'layout', 'path', W]))['boxes'].Lista, 'name');
  var Cuerpo := Lay['CuerpoA'];
  Blo := Cada(Bloque(W, 'CuerpoA'), function(L: string): string
begin
  Result := L.Trim;
end);
  Check('V3 VCL a 96 PPI, insert de un alTop junto a un alClient: el vecino se escribe realineado, donde lo pone el ' +
      'layout (ROJO contra la 1.31: Top = 0 y Height = 420 con el layout a 41/379)', not Fallo(R) and
    (Cuerpo['y'].Num = 41) and MatchStr(Format('Top = %s', [Cuerpo['y'].Txt]), Blo) and
    MatchStr(Format('Height = %s', [Cuerpo['h'].Txt]), Blo), Dice([Junta(Blo), Cuerpo.Txt, Copy(R, 1, 300)]));
  Check('V4 ...y la respuesta lo dice en othersWritten (ROJO contra la 1.31)',
    Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('CuerpoA: Top = ');
end), Otros(R).Txt);
  // V5 (K13 del cierre de la 1.32.0, MEDIDO en el IDE por David el 7-dic): el vecino que el gesto realinea se escribe ENTERO
  // como lo escribe el juez. El IDE pierde al cargar los Explicit* del fichero (10/10/185/41 del primer insert) - su explicito
  // pasa a ser lo cargado - y el realineado no lo toca: guarda los de la carga donde difieren de lo nuevo y quita los demas.
  // La teoria del 6-dic (se quedan los del fichero) era falsa, y el arreglo de entonces cortaba la mezcla al reves
  var Explicitos := ExplicitosDeLaCarga(Antes, Blo);
  Check('V5 ...y sus Explicit* son los de su carga, como los guarda el IDE (K13; ROJO contra la regla de presencia: ' +
      'dejaba los del fichero)', (Explicitos <> nil) and Iguales(LosQue(Blo, function(const L: string): Boolean
begin
  Result := L.StartsWith('Explicit');
end), Explicitos), Dice([Junta(Blo), Junta(Explicitos), Otros(R).Txt]));
  // V6 (regla 7: el helper lo comparte set desde la 1.31): set del alto del alTop
  Antes := Blo;
  R := D(['command', 'set', 'path', W, 'component', 'CabeceraA', 'prop', 'Height', 'value', '61']);
  Lay := PorClave(TJson.De(D(['command', 'layout', 'path', W]))['boxes'].Lista, 'name');
  Cuerpo := Lay['CuerpoA'];
  Blo := Cada(Bloque(W, 'CuerpoA'), function(L: string): string
begin
  Result := L.Trim;
end);
  Explicitos := ExplicitosDeLaCarga(Antes, Blo);
  Check('V6 set Height del alTop: el vecino alClient le sigue, con los Explicit* de su carga (K13)', not Fallo(R) and
    (Cuerpo['y'].Num = 61) and MatchStr('Top = 61', Blo) and MatchStr(Format('Height = %s', [Cuerpo['h'].Txt]), Blo) and
    (Explicitos <> nil) and Iguales(LosQue(Blo, function(const L: string): Boolean
begin
  Result := L.StartsWith('Explicit');
end), Explicitos), Dice([Junta(Blo), Junta(Explicitos), Cuerpo.Txt, Otros(R).Txt, Copy(R, 1, 300)]));
  // K13: el MISMO form y el MISMO gesto que David hizo en el IDE el 7-dic-2026 (K13Ide2 en test-mcp-server: un proyecto de
  // delphi_create, insert de un TPanel alTop de 41 y un TMemo alClient, Height del panel a 100 en el Object Inspector,
  // Ctrl+S). El bloque del vecino es, linea a linea, el que guardo el IDE
  var VK := VCL + '_k13';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'K13b', 'dir', VK]);
  var K := Ficheros(VK, '*.dfm')[0];
  R := D(['command', 'insert', 'path', K, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Panel1', 'props', 'Align=alTop;Height=41']),
    Obj(['classname', 'TMemo', 'component', 'Memo1', 'props', 'Align=alClient'])])]);
  Check('fixture K13: el memo nace con sus cuatro Explicit* (los del sitio donde se suelta)', not Fallo(R) and
    (Length(LosQue(Bloque(K, 'Memo1'), function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('Explicit');
end)) = 4), Junta(Bloque(K, 'Memo1')));
  R := D(['command', 'set', 'path', K, 'component', 'Panel1', 'prop', 'Height', 'value', '100']);
  var GuardoELIDE: TArray<string> := ['object Memo1: TMemo', 'Left = 0', 'Top = 100', 'Width = 620', 'Height = 320',
    'Align = alClient', 'TabOrder = 1', 'ExplicitTop = 41', 'ExplicitHeight = 379', 'end'];
  Check('K13 el vecino realineado, linea a linea como lo guardo el IDE (ROJO contra la regla de presencia: los cuatro ' +
      'Explicit* del fichero)', not Fallo(R) and Iguales(Cada(Bloque(K, 'Memo1'), function(L: string): string
begin
  Result := L.Trim;
end), GuardoELIDE), Dice([Junta(Bloque(K, 'Memo1')), Copy(R, 1, 300)]));
  // K13e (medido en produccion el 7-dic-2026, tras K13): el vecino que el gesto toca se escribia ENTERO como lo escribe el
  // juez, y el juez no escribe lo que su ayudante no pudo aplicar - un evento (alli no hay codigo), una referencia de otro
  // modulo -: othersRemoved decia "Memo1: OnChange" y la linea se iba. El IDE las guarda; el servidor las conserva
  // (LaConservaDelFichero, la regla del componente tocado desde la 1.22.1)
  var VE := VCL + '_k13e';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'K13e', 'dir', VE]);
  var KE := Ficheros(VE, '*.dfm')[0];
  D(['command', 'insert', 'path', KE, 'items', Lista([Obj(['classname', 'TPanel', 'component', 'Panel1', 'props',
    'Align=alTop;Height=41']), Obj(['classname', 'TMemo', 'component', 'Memo1', 'props', 'Align=alClient'])])]);
  Llama('delphi_edit', ['path', KE.Substring(0, Length(KE) - 4) + '.pas', 'insert', 'metodo', 'inclass', 'TFormMain', 'visibility', 'published', 'code', '''
    procedure Memo1Change(Sender: TObject);
    begin
      Caption := Memo1.Text;
    end;
    ''']);
  R := D(['command', 'set', 'path', KE, 'component', 'Memo1', 'prop', 'OnChange', 'value', 'Memo1Change']);
  // la de otro modulo, a mano: set la juzgaria contra el form
  var ElTexto := LeeBom(KE);
  EscribeBom(KE, ElTexto.Replace('    OnChange = Memo1Change'#13#10,
    '    OnChange = Memo1Change'#13#10'    PopupMenu = DatosRemotos.Menu1'#13#10));
  Check('fixture K13e: el memo alClient con su evento y una referencia de otro modulo', not Fallo(R) and
    MatchStr('OnChange = Memo1Change', Cada(Bloque(KE, 'Memo1'), function(L: string): string
begin
  Result := L.Trim;
end)) and MatchStr('PopupMenu = DatosRemotos.Menu1', Cada(Bloque(KE, 'Memo1'), function(L: string): string
begin
  Result := L.Trim;
end)), Dice([Copy(R, 1, 300), Junta(Bloque(KE, 'Memo1'))]));
  R := D(['command', 'set', 'path', KE, 'component', 'Panel1', 'prop', 'Height', 'value', '100']);
  Blo := Cada(Bloque(KE, 'Memo1'), function(L: string): string
begin
  Result := L.Trim;
end);
  var Quitadas := TJson.De(R)['othersRemoved'];
  Check('K13e el vecino realineado conserva su evento y su referencia de otro modulo (ROJO contra la candidata del ' +
      '7-dic: othersRemoved "Memo1: OnChange" y la linea fuera)', not Fallo(R) and MatchStr('Top = 100', Blo) and
    MatchStr('OnChange = Memo1Change', Blo) and MatchStr('PopupMenu = DatosRemotos.Menu1', Blo) and
    not Quitadas.Trae('Memo1: OnChange') and not Quitadas.Trae('Memo1: PopupMenu') and
    Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Memo1: Top = 100');
end), Dice([Junta(Blo), Quitadas.Txt, Otros(R).Txt, Copy(R, 1, 300)]));
  // V7: un control SIN pestana (un TLabel alBottom): el juez del orden no lo suelta con --dropped y el CON no se guardaba
  // (solo con pestana: con el SIN de antes no habia diferencia que buscar)
  R := D(['command', 'insert', 'path', W, 'classname', 'TLabel', 'component', 'PieA', 'props', 'Align=alBottom']);
  Lay := PorClave(TJson.De(D(['command', 'layout', 'path', W]))['boxes'].Lista, 'name');
  Cuerpo := Lay['CuerpoA'];
  Blo := Cada(Bloque(W, 'CuerpoA'), function(L: string): string
begin
  Result := L.Trim;
end);
  Check('V7 insert de un TLabel alBottom (sin TabOrder): el vecino alClient se escribe donde lo pone el layout (ROJO ' +
      'contra el CON solo con pestana)', not Fallo(R) and (Cuerpo['h'].Num(0) < 359) and
    MatchStr(Format('Height = %s', [Cuerpo['h'].Txt]), Blo) and Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('CuerpoA: Height = ');
end), Dice([Junta(Blo), Cuerpo.Txt, Otros(R).Txt, Copy(R, 1, 300)]));
  // V8: set parent= del alTop a otro panel: lo que deja en su padre viejo se realinea (CuerpoA vuelve arriba)
  R := D(['command', 'insert', 'path', W, 'classname', 'TPanel', 'component', 'CajaA']);
  Check('fixture: un panel suelto para llevarle el alTop', not Fallo(R) and (Bloque(W, 'CajaA') <> nil), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', W, 'component', 'CabeceraA', 'parent', 'CajaA']);
  Lay := PorClave(TJson.De(D(['command', 'layout', 'path', W]))['boxes'].Lista, 'name');
  Cuerpo := Lay['CuerpoA'];
  Blo := Cada(Bloque(W, 'CuerpoA'), function(L: string): string
begin
  Result := L.Trim;
end);
  Check('V8 set parent= del alTop a otro panel: el vecino alClient vuelve arriba, donde lo pone el layout (ROJO contra ' +
      'la 1.31: el SIN era el mismo texto movido)', not Fallo(R) and (Cuerpo['y'].Num = 0) and MatchStr('Top = 0', Blo) and
    MatchStr(Format('Height = %s', [Cuerpo['h'].Txt]), Blo) and Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('CuerpoA: Top = 0');
end), Dice([Junta(Blo), Cuerpo.Txt, Otros(R).Txt, Copy(R, 1, 300)]));
  // V9 (revisor del paisaje de la 1.31.1): un alClient escrito a mano SIN Top ni Height. La regla de presencia cortaba las dos
  // direcciones, y la carga le PONE esas lineas: en un set de su vecino ya no recibia las suyas (el IDE si las escribe). Solo
  // corta lo que la carga QUITA (los Explicit* de V5)
  var VM := VCL + '_mano';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Om', 'dir', VM]);
  var M := Ficheros(VM, '*.dfm')[0];
  D(['command', 'insert', 'path', M, 'classname', 'TPanel', 'component', 'CuerpoM', 'props', 'Align=alClient']);
  R := D(['command', 'insert', 'path', M, 'classname', 'TPanel', 'component', 'CabM', 'props', 'Align=alTop;Height=41']);
  var LasLineas := LeeBom(M).Split([#13#10]);
  var I0 := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := (L.Trim = 'object CuerpoM: TPanel');
end);
  var I1 := SigueEn(LasLineas, I0, 'end');
  LasLineas := Copy(LasLineas, 0, I0) + LosQue(Tajada(LasLineas, I0, I1), function(const L: string): Boolean
begin
  Result := not ((L.Trim.StartsWith('Top =') or L.Trim.StartsWith('Height =')));
end) + Copy(LasLineas, I1, MaxInt);
  EscribeBom(M, string.Join(#13#10, LasLineas));
  Check('fixture: CuerpoM alClient sin Top ni Height en el fichero', not Fallo(R) and
    not Alguno(Bloque(M, 'CuerpoM'), function(const L: string): Boolean
begin
  Result := (L.Trim.StartsWith('Top =') or L.Trim.StartsWith('Height ='));
end), Junta(Bloque(M, 'CuerpoM')));
  R := D(['command', 'set', 'path', M, 'component', 'CabM', 'prop', 'Height', 'value', '61']);
  Blo := Cada(Bloque(M, 'CuerpoM'), function(L: string): string
begin
  Result := L.Trim;
end);
  // el alto, el que da el layout (como V6), no un numero escrito aqui
  var AltoM := PorClave(TJson.De(D(['command', 'layout', 'path', M]))['boxes'].Lista, 'name')['CuerpoM']['h'];
  Check('V9 set Height del alTop junto a un alClient escrito a mano sin Top/Height: el vecino recibe los suyos (ROJO ' +
      'contra 958e79e2: la regla de presencia cortaba tambien lo que la carga pone)', not Fallo(R) and
    MatchStr('Top = 61', Blo) and AltoM.Algo and MatchStr(Format('Height = %s', [AltoM.Txt]), Blo) and
    Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('CuerpoM: Top = 61');
end), Dice([Junta(Blo), Otros(R).Txt, Copy(R, 1, 300)]));
  // V10 (revisor del paisaje de la 1.31.1): en una TANDA, un frame del proyecto y despues un alTop. El CON del alTop (juez de
  // propiedades) leia la unidad del DISCO, sin el uses del frame del item de antes: cargaba un sustituto y escribia en el
  // frame lo suyo (Caption = 'TMarco', Color, ParentBackground), y no realineaba al alClient. Ahora lee la unidad como
  // quedara, como el juez del orden (medido, sonda_tanda_frame)
  var VF := VCL + '_frame';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ofr', 'dir', VF]);
  var DPF := Ficheros(VF, '*.dproj')[0];
  // el form del proyecto, ANTES de que el frame traiga el suyo
  var T := Ficheros(VF, '*.dfm')[0];
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarco', 'formname', 'Marco', 'project', DPF]);
  R := D(['command', 'insert', 'path', T, 'classname', 'TPanel', 'component', 'CuerpoT', 'props', 'Align=alClient']);
  Check('fixture: un alClient y un frame del proyecto', not Fallo(R) and (Bloque(T, 'CuerpoT') <> nil), Copy(R, 1, 300));
  R := D(['command', 'insert', 'path', T, 'items',
    Lista([Obj(['classname', 'TMarco', 'component', 'Marco1']),
    Obj(['classname', 'TPanel', 'component', 'CabT', 'props', 'Align=alTop;Height=41'])])]);
  var Items := TJson.De(R)['items'];
  var O2: TJson;
  if Length(Items.Lista) = 2 then
    O2 := Items.Debe('[1]')['othersWritten']
  else
    O2 := TJson.De('');
  var Marco := Cada(Bloque(T, 'Marco1'), function(L: string): string
begin
  Result := L.Trim;
end);
  Check('V10 tanda con un frame del proyecto y un alTop: el alClient se realinea y el frame no recibe nada, ni en ' +
      'othersWritten ni en el fichero (ROJO contra 958e79e2: Marco1: Caption = TMarco, Color...)', not Fallo(R) and
    Alguno(O2.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('CuerpoT: Top = 41');
end) and not Alguno(O2.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Marco1:');
end) and (Marco <> nil) and Marco[0].StartsWith('inline Marco1:') and not Alguno(Marco, function(const L: string): Boolean
begin
  Result := (L.StartsWith('Caption =') or L.StartsWith('Color =') or L.StartsWith('ParentBackground ='));
end), Dice([O2.Txt, Junta(Marco), Copy(R, 1, 300)]));
  // V2: en insert, lo que se escribe en otros sale de comparar el form soltado con EL MISMO leido sin soltar. Se comparaba con
  // el juez de propiedades, que escala el nuevo al PPI del form: a 120 PPI un alTop de 51 dejaba escrito su vecino alClient a
  // 41 (el alto sin escalar), y el layout lo ponia en 51 (revisor del paisaje de la 1.31; medido, sonda_insert_ppi)
  LasLineas := LeeBom(V).Split([#13#10]);
  var KLeido := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('Caption =');
end);
  System.Insert(['  PixelsPerInch = 120'], LasLineas, KLeido + 1);
  EscribeBom(V, string.Join(#13#10, LasLineas));
  R := D(['command', 'insert', 'path', V, 'classname', 'TMemo', 'component', 'MemoV', 'props', 'Align=alClient']);
  Check('fixture: un TMemo alClient en el form VCL a 120 PPI', not Fallo(R) and (Bloque(V, 'MemoV') <> nil), Copy(R, 1, 300));
  R := D(['command', 'insert', 'path', V, 'classname', 'TPanel', 'component', 'BandaV', 'props', 'Align=alTop']);
  O := Otros(R);
  Lay := PorClave(TJson.De(D(['command', 'layout', 'path', V]))['boxes'].Lista, 'name');
  var Memo := Lay['MemoV'];
  var Malos := LosQue(O.Textos, function(const X: string): Boolean
begin
  Result := (X.StartsWith('MemoV: Top = ') and (X.Split(['= '])[1] <> Memo['y'].Txt)) or
    (X.StartsWith('MemoV: Height = ') and (X.Split(['= '])[1] <> Memo['h'].Txt));
end);
  Check('V2 VCL a 120 PPI, insert de un alTop junto a un alClient: lo que othersWritten escribe del vecino casa con ' +
      'donde el layout lo pone (ROJO contra la 1.31.0 de antes del revisor: Top = 41 con el panel a 51)', not Fallo(R) and
    Memo.Algo and (Malos = nil) and Alguno(O.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('MemoV: Top = ');
end), Dice([O.Txt, Memo.Txt, Copy(R, 1, 300)]));
  // FMX: la pestana activa
  R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TTabControl', 'component', 'Pest', 'props',
    'Position.X=330;Position.Y=12;Width=280;Height=200']),
    Obj(['classname', 'TTabItem', 'component', 'TabA', 'parent', 'Pest']),
    Obj(['classname', 'TTabItem', 'component', 'TabB', 'parent', 'Pest'])])]);
  Check('T1 insert items de un TTabControl con dos TTabItem: activa la ultima soltada, como el IDE (ROJO)', not Fallo(R) and
    Alguno(Bloque(F, 'Pest'), function(const L: string): Boolean
begin
  Result := (L.Trim = 'TabIndex = 1');
end), Dice([Copy(R, 1, 300), Junta(Copy(Bloque(F, 'Pest'), 0, 12))]));
  var J := TJson.De(R);
  Items := J['items'];
  Check('T2 ...y el TTabControl, que es de la misma tanda, no sale como otro componente tocado', (Length(Items.Lista) = 3) and
    not J.Trae('othersWritten') and not Alguno(Items.Lista, function(const X: TJson): Boolean
begin
  Result := X.Trae('othersWritten');
end), Copy(R, 1, 600));
  R := D(['command', 'insert', 'path', F, 'classname', 'TTabItem', 'component', 'TabC', 'parent', 'Pest']);
  Check('T3 insert de uno mas en el mismo TTabControl: pasa a ser la activa (ROJO)', not Fallo(R) and
    Alguno(Bloque(F, 'Pest'), function(const L: string): Boolean
begin
  Result := (L.Trim = 'TabIndex = 2');
end) and Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Pest: TabIndex = 2');
end), Dice([Copy(R, 1, 400), Junta(Copy(Bloque(F, 'Pest'), 0, 12))]));
  // T5 (P9 de la 1.31, 1.32): el bloque de la activa lleva IsSelected = True, como lo guarda el IDE, y la que deja de serlo,
  // False. Su bloque sale del juez de propiedades, que no la soltaba: ahora la suelta (--dropped)
  Check('T5 ...y su bloque dice IsSelected = True, y la de antes False (ROJO contra la 1.31.0: False en las dos)',
    MatchStr('IsSelected = True', Cada(Bloque(F, 'TabC'), function(L: string): string
begin
  Result := L.Trim;
end)) and MatchStr('IsSelected = False', Cada(Bloque(F, 'TabB'), function(L: string): string
begin
  Result := L.Trim;
end)) and Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('TabB: IsSelected = False');
end), Dice([Junta(Bloque(F, 'TabC')), Junta(Bloque(F, 'TabB')), Otros(R).Txt]));
  R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TTabControl', 'component', 'Pest2', 'props',
    'Position.X=330;Position.Y=430;Width=280;Height=200']),
    Obj(['classname', 'TTabItem', 'component', 'TabX', 'parent', 'Pest2'])])]);
  Check('fixture: otro TTabControl con su pestana activa', not Fallo(R) and
    Alguno(Bloque(F, 'Pest2'), function(const L: string): Boolean
begin
  Result := (L.Trim = 'TabIndex = 0');
end), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', F, 'component', 'TabC', 'parent', 'Pest2']);
  Check('T4 set parent= de un TTabItem a otro TTabControl: pasa a ser la activa de su padre nuevo (ROJO)', not Fallo(R) and
    Alguno(Bloque(F, 'Pest2'), function(const L: string): Boolean
begin
  Result := (L.Trim = 'TabIndex = 1');
end) and Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Pest2: TabIndex = 1');
end), Dice([Copy(R, 1, 400), Junta(Copy(Bloque(F, 'Pest2'), 0, 12))]));
  // T6 (K11): con el TabOrder del agente el insert no soltaba la pestana (--dropped iba atado a que el IDE le diera el suyo) y
  // el ayudante soltaba DESPUES de lo puesto: el TabOrder del agente se perdia. Medido en produccion (1.31.1): sin TabIndex en
  // othersWritten e IsSelected = False
  R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TTabControl', 'component', 'Pest3', 'props',
    'Position.X=12;Position.Y=430;Width=280;Height=200']),
    Obj(['classname', 'TTabItem', 'component', 'TabP', 'parent', 'Pest3'])])]);
  Check('fixture: un TTabControl con una pestana', not Fallo(R) and (Bloque(F, 'TabP') <> nil), Copy(R, 1, 300));
  R := D(['command', 'insert', 'path', F, 'classname', 'TTabItem', 'component', 'TabQ', 'parent', 'Pest3', 'props',
    'TabOrder=1']);
  Check('T6 insert de un TTabItem con TabOrder del agente: pasa a ser la activa, como sin el (ROJO contra la 1.31.0: ni ' +
      'TabIndex ni IsSelected)', not Fallo(R) and Alguno(Bloque(F, 'Pest3'), function(const L: string): Boolean
begin
  Result := (L.Trim = 'TabIndex = 1');
end) and MatchStr('IsSelected = True', Cada(Bloque(F, 'TabQ'), function(L: string): string
begin
  Result := L.Trim;
end)) and Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Pest3: TabIndex = 1');
end), Dice([Copy(R, 1, 500), Junta(Copy(Bloque(F, 'Pest3'), 0, 12)), Junta(Bloque(F, 'TabQ'))]));
  var Pt := LosQue(TJson.De(R)['props'].Lista, function(const P: TJson): Boolean
begin
  Result := (P['prop'].Txt = 'TabOrder');
end);
  Check('T6b ...y no dice "previous" de un componente nuevo (era el bloque que compusimos antes de lo puesto, nunca ' +
      'escrito: "previous 1" de un TabOrder que el IDE guarda en 0; ROJO contra la candidata del 7-dic, medido por ' +
      'Haiku), con storedAs 0 y TabOrder = 0 en el fichero, como las pestanas de los Samples', (Length(Pt) = 1) and
    not Pt[0].Trae('previous') and (Pt[0]['storedAs'].Txt = '0') and
    MatchStr('TabOrder = 0', Cada(Bloque(F, 'TabQ'), function(L: string): string
begin
  Result := L.Trim;
end)), Dice([Pt, Junta(Bloque(F, 'TabQ'))]));
  // una clase con su unidad
  R := D(['command', 'info', 'classname', 'FMX.Grid.TColumn', 'framework', 'fmx', 'filter', 'Header']);
  Check('C1 info de una clase con su unidad delante, como Pascal: la de esa unidad (ROJO contra 1.30.1)',
    (TJson.De(R)['unit'].Txt = 'FMX.Grid') and (TJson.De(R)['class'].Txt = 'TColumn'), Copy(R, 1, 300));
  R := D(['command', 'info', 'classname', 'FMX.Grid.TNoHay', 'framework', 'fmx']);
  Check('C2 (guarda) una que esa unidad no declara: DSGN-015', Abre(R, SR_DESIGNER_CLASS_FMT), Copy(R, 1, 300));
  // C4 (K16 del cierre de la 1.32.0): una que existe, con una unidad delante que no la declara, decia DSGN-015 ("un typo o una
  // clase no instalada"): la clase sola, por la tabla, dice donde esta. Por info y por insert, los dos llamadores de
  // ClaseQueNoEsta (regla 7)
  R := D(['command', 'info', 'classname', 'Vcl.Foo.TButton', 'framework', 'vcl']);
  Check('C4 info de Vcl.Foo.TButton: DSGN-218 con la unidad que la declara (ROJO contra 1.31.0: DSGN-015)',
    Abre(R, SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT) and R.Contains('Vcl.StdCtrls'), Copy(R, 1, 400));
  R := D(['command', 'insert', 'path', V, 'classname', 'Vcl.Foo.TButton', 'component', 'BotonC4']);
  Check('C4b ...y el insert, lo mismo y nada escrito', Abre(R, SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT) and
    R.Contains('Vcl.StdCtrls') and (Bloque(V, 'BotonC4') = nil), Copy(R, 1, 400));
  // una ANIDADA tambien lleva punto: la tabla la escribe con su contenedor, y DSGN-155 manda pedirla asi (revisor del paisaje
  // de la 1.31: partir siempre por el ultimo punto la dejo sin encontrar)
  R := D(['command', 'info', 'classname', 'TGridPanelLayout.TColumnCollection', 'framework', 'fmx']);
  Check('C3 info de una clase anidada (TGridPanelLayout.TColumnCollection): la encuentra (ROJO contra 1.31.0 de antes ' +
      'del revisor: DSGN-015)', not Fallo(R) and TJson.De(R)['class'].Algo, Copy(R, 1, 300));
  R := D(['command', 'info', 'classname', 'FMX.Layouts.TGridPanelLayout.TColumnCollection', 'framework', 'fmx']);
  Check('C3b ...y con su unidad delante, la frontera unidad/clase la dice la tabla', not Fallo(R) and
    (TJson.De(R)['unit'].Txt = 'FMX.Layouts'), Copy(R, 1, 300));
  // set parent= y la sangria
  R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Caja1', 'props', 'Position.X=12;Position.Y=230']),
    Obj(['classname', 'TPanel', 'component', 'Caja2', 'props', 'Position.X=230;Position.Y=230']),
    Obj(['classname', 'TLabel', 'component', 'Hijo', 'parent', 'Caja1'])])]);
  Check('fixture: dos cajas y un hijo', not Fallo(R) and (Bloque(F, 'Hijo') <> nil), Copy(R, 1, 300));
  ElTexto := LeeBom(F);
  var Viejo := string.Join(#13#10, Bloque(F, 'Hijo'));
  ElTexto := ElTexto.Replace(Viejo, string.Join(#13#10, Cada(Bloque(F, 'Hijo'), function(L: string): string
begin
  Result := StringOfChar(' ', 14) + L;
end)));
  EscribeCrudo(F, #$EF#$BB#$BF + AUtf8(ElTexto));
  Check('fixture: el bloque de Hijo sangrado a mano a 18', (Bloque(F, 'Hijo')[0]).StartsWith(StringOfChar(' ', 18) + 'object'),
    Junta(Copy(Bloque(F, 'Hijo'), 0, 2)));
  R := D(['command', 'set', 'path', F, 'component', 'Hijo', 'parent', 'Caja2']);
  var B := Bloque(F, 'Hijo');
  Check('R1 set parent= de un bloque sangrado a mano: a la sangria de su nuevo nivel (ROJO contra 1.30.1)', not Fallo(R) and
    (B <> nil) and B[0].StartsWith('    object Hijo:') and B[1].StartsWith('      ') and not (B[1].StartsWith('       ')) and
    (B[High(B)] = '    end'), Dice([Copy(R, 1, 300), Junta(Copy(B, 0, 3)), Junta(Copy(B, Length(B) - 1, 1))]));
  // una referencia al ancestro
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Her', 'dir', HER]);
  var DPR := HER + '\Her.dpr';
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UBase', 'project', DPR, 'formname', 'FormBase', 'autocreate',
    'no']);
  Check('fixture: form base', not Fallo(R), Copy(R, 1, 200));
  var Bdfm := HER + '\UBase.dfm';
  var Bpas := HER + '\UBase.pas';
  var Dfm: string;
  if TalCual(Bdfm) <> '' then
    Dfm := LeeBom(Bdfm)
  else
    Dfm := '';
  var Fin := Dfm.TrimRight.LastIndexOf('end');
  EscribeBom(Bdfm, Copy(Dfm, 1, Fin) + '  object BtnBase: TButton'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    ' +
      'Width = 75'#13#10'    Height = 25'#13#10'    Caption = ''Base'''#13#10'    TabOrder = 0'#13#10'  end'#13#10'  ' +
      'object DSFicha: TDataSource'#13#10'    Left = 120'#13#10'    Top = 8'#13#10'  end'#13#10 + Dfm.Substring(Fin));
  var Pas := LeeBom(Bpas);
  Pas := StringReplace(Pas, 'Vcl.Dialogs;', 'Vcl.Dialogs, Vcl.StdCtrls, Data.DB;', []);
  Pas := StringReplace(Pas, 'TFormBase = class(TForm)'#13#10,
    'TFormBase = class(TForm)'#13#10'    BtnBase: TButton;'#13#10'    DSFicha: TDataSource;'#13#10, []);
  EscribeBom(Bpas, Pas);
  Check('fixture: la base trae DSFicha y BtnBase', Pas.Contains('DSFicha: TDataSource;') and Pas.Contains('Data.DB'),
    Copy(Pas, 1, 500));
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UHija', 'project', DPR, 'formname', 'FormHija', 'ancestor',
    'TFormBase']);
  var Hdfm := HER + '\UHija.dfm';
  Check('fixture: form hija heredada', not Fallo(R) and TalCual(Hdfm).Contains('inherited'), Copy(R, 1, 300));
  R := D(['command', 'insert', 'path', Hdfm, 'classname', 'TDBEdit', 'component', 'EdNombre']);
  Check('fixture: un TDBEdit en la hija', not Fallo(R) and (Bloque(Hdfm, 'EdNombre') <> nil), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', Hdfm, 'component', 'EdNombre', 'prop', 'DataSource', 'value', 'DSFicha']);
  Check('H1 set de una referencia a un componente del ancestro: se escribe (ROJO contra 1.30.1: DSGN-098)', not Fallo(R) and
    Alguno(Bloque(Hdfm, 'EdNombre'), function(const L: string): Boolean
begin
  Result := (L.Trim = 'DataSource = DSFicha');
end), Dice([Copy(R, 1, 300), Junta(Bloque(Hdfm, 'EdNombre'))]));
  var DeAntes := TalCual(Hdfm);
  R := D(['command', 'set', 'path', Hdfm, 'component', 'EdNombre', 'prop', 'DataSource', 'value', 'NoHay']);
  Check('H2 (guarda) una que no esta ni en el ancestro: DSGN-098, nada escrito',
    Abre(R, SR_DESIGNER_REFERENCIA_NO_ESTA_FMT) and (TalCual(Hdfm) = DeAntes), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', Hdfm, 'component', 'EdNombre', 'prop', 'DataSource', 'value', 'BtnBase']);
  Check('H3 una del ancestro de otro tipo: la negativa del TIPO, no la de que no esta (ROJO contra 1.30.1)',
    Abre(R, SR_DESIGNER_REFERENCIA_TIPO_FMT) and (TalCual(Hdfm) = DeAntes), Copy(R, 1, 300));
  // delete: lo que quitarlo hace en otros (K15) Un form escrito a mano con lo que hace falta: un boton con Action (insert no
  // suelta una TAction dentro de su lista: su padre no es la raiz, DSGN-210), dos alTop y un alClient, y uno al que nadie
  // nombra
  var BOR := Jaula + '\borra';
  CreaCarpeta(BOR);
  Bdfm := BOR + '\UBorra.dfm';
  Escribe(Bdfm.Substring(0, Length(Bdfm) - 4) + '.pas', Crlf('''
    unit UBorra;

    interface

    uses
      System.SysUtils, System.Classes, System.Actions, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
      Vcl.ExtCtrls, Vcl.ActnList;

    type
      TFormBorra = class(TForm)
        PanelArriba: TPanel;
        PanelTop: TPanel;
        Button1: TButton;
        MemoC: TMemo;
        ActionList1: TActionList;
        Action1: TAction;
        Reloj: TTimer;
      private
      public
      end;

    var
      FormBorra: TFormBorra;

    implementation

    {$R *.dfm}

    end.

    '''));
  Escribe(Bdfm, Crlf('''
    object FormBorra: TFormBorra
      Left = 0
      Top = 0
      Caption = 'FormBorra'
      ClientHeight = 441
      ClientWidth = 624
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      TextHeight = 15
      object PanelArriba: TPanel
        Left = 0
        Top = 0
        Width = 624
        Height = 30
        Align = alTop
        TabOrder = 0
      end
      object PanelTop: TPanel
        Left = 0
        Top = 30
        Width = 624
        Height = 41
        Align = alTop
        TabOrder = 1
        object Button1: TButton
          Left = 8
          Top = 8
          Width = 75
          Height = 25
          Action = Action1
          TabOrder = 0
        end
      end
      object MemoC: TMemo
        Left = 0
        Top = 71
        Width = 624
        Height = 370
        Align = alClient
        TabOrder = 2
      end
      object ActionList1: TActionList
        Left = 200
        Top = 200
        object Action1: TAction
          Caption = 'Guardar'
          Hint = 'Guarda el registro'
        end
      end
      object Reloj: TTimer
        Left = 300
        Top = 200
      end
    end

    '''));
  R := D(['command', 'delete', 'path', Bdfm, 'component', 'Action1']);
  Blo := Cada(Bloque(Bdfm, 'Button1'), function(L: string): string
begin
  Result := L.Trim;
end);
  Check('B1 delete de la TAction de un boton: el boton se queda su Caption y su Hint, como en el IDE (ROJO contra la ' +
      '1.31.0: sin texto)', not Fallo(R) and MatchStr('Caption = ''Guardar''', Blo) and
    MatchStr('Hint = ''Guarda el registro''', Blo) and not Alguno(Blo, function(const L: string): Boolean
begin
  Result := L.StartsWith('Action =');
end), Dice([Copy(R, 1, 500), Junta(Blo)]));
  Check('B1b ...y la respuesta lo dice en othersWritten, con DSGN-207',
    Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Button1: Caption = ''Guardar''');
end) and Es(R, SN_DESIGNER_EN_OTROS), Copy(R, 1, 600));
  DeAntes := TalCual(Bdfm);
  var Reloj := string.Join('', Cada(Bloque(Bdfm, 'Reloj'), function(L: string): string
begin
  Result := L + #13#10;
end));
  R := D(['command', 'delete', 'path', Bdfm, 'component', 'Reloj']);
  Check('B2 (guarda, regla 7) delete de uno al que nadie nombra: el form es el de antes sin su bloque, nada en otros',
    not Fallo(R) and (Reloj <> '') and (TalCual(Bdfm) = DeAntes.Replace(Reloj, '')) and not Otros(R).Algo and
    not TJson.De(R).Trae('othersRemoved'), Dice([Copy(R, 1, 500), TalCual(Bdfm)]));
  R := D(['command', 'delete', 'path', Bdfm, 'component', 'PanelArriba']);
  var Top := Cada(Bloque(Bdfm, 'PanelTop'), function(L: string): string
begin
  Result := L.Trim;
end);
  var LasDeMemo := Cada(Bloque(Bdfm, 'MemoC'), function(L: string): string
begin
  Result := L.Trim;
end);
  Check('B3 delete de un alTop: el de debajo sube y el alClient crece, como en el IDE (ROJO contra la 1.31.0)',
    not Fallo(R) and MatchStr('Top = 0', Top) and MatchStr('Top = 41', LasDeMemo) and MatchStr('Height = 400', LasDeMemo) and
    Alguno(Otros(R).Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('MemoC: Top = 41');
end), Dice([Copy(R, 1, 600), Junta(Top), Memo.Txt]));
  // S14: un .dfm sin objeto (solo un comentario de linea no lo es: el parser del IDE no lo leeria; vacio)
  var VAC := Jaula + '\vacio';
  CreaCarpeta(VAC);
  var Vdfm := VAC + '\UVacio.dfm';
  EscribeCrudo(Vdfm, #13#10);
  Escribe(Vdfm.Substring(0, Length(Vdfm) - 4) + '.pas', Crlf('''
    unit UVacio;

    interface

    uses
      Vcl.Forms;

    type
      TFormVacio = class(TForm)
      end;

    implementation

    {$R *.dfm}

    end.

    '''));
  var Respuestas := Dic(['tree', D(['command', 'tree', 'path', Vdfm]), 'get',
    D(['command', 'get', 'path', Vdfm, 'component', 'Uno']), 'layout', D(['command', 'layout', 'path', Vdfm]),
    'layout component=', D(['command', 'layout', 'path', Vdfm, 'component', 'Uno']), 'set',
    D(['command', 'set', 'path', Vdfm, 'component', 'Uno', 'prop', 'Left', 'value', '1']), 'insert',
    D(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', 'Uno']), 'delete',
    D(['command', 'delete', 'path', Vdfm, 'component', 'Uno'])]);
  Check('S14 un .dfm sin objeto: los siete comandos dan DSGN-014 (ROJO contra la 1.31.0: layout DSGN-031, tree root ' +
      'null) y el fichero sigue como estaba', Todos(Respuestas.Valores, function(const VLeido: TJson): Boolean
begin
  Result := Abre(VLeido.Txt, SR_DESIGNER_EMPTY);
end) and (Crudo(Vdfm) = #13#10), DicDe(Respuestas.Textos, function(KLeido: string): string
begin
  Result := Copy(Respuestas.Debe(KLeido).Txt, 1, 160);
end).Txt);
  var TLeido := Respuestas.Debe('tree');
  Check('S14b ...y DSGN-014 dice el paso siguiente: la papelera, delphi_upload (lo juzga el parser del IDE) o ' +
      'delphi_create para uno nuevo (ROJO contra la candidata del 7-dic: "The file contains no object.", Haiku)',
    TLeido.Trae('includetrash') and TLeido.Trae('delphi_upload') and TLeido.Trae('delphi_create'), Copy(TLeido.Txt, 1, 400));
  // SP: el vecino es de una clase que ningun paquete trae: quien contesta por el es su sustituto, y se le escribian el
  // Caption, el Color y el ParentBackground del sustituto - la clase de verdad no los publica y el form dejaba de cargar
  // (revisor de la 1.38, medido; la 1.37 igual)
  var SPD := Jaula + '\sinpaquete';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Sp', 'dir', SPD]);
  var SPF := SPD + '\UMain.dfm';
  R := D(['command', 'insert', 'path', SPF, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Marco', 'props', 'Width=300;Height=200']),
    Obj(['classname', 'TEdit', 'component', 'Viejo', 'parent', 'Marco', 'props', 'Top=50'])])]);
  Check('fixture: un panel con un edit', not Fallo(R), Copy(R, 1, 300));
  var Raro: TArray<string> := ['    object Raro: TClaseSinPaquete', '      Left = 1', '      Top = 100', '      Width = 298',
    '      Height = 99', '      Align = alBottom', '      TabOrder = 1', '    end'];
  var Ls := TalCual(SPF).Split([#13#10]);
  Fin := MaxIntValue(IndicesDe(Ls, function(const L: string): Boolean
begin
  Result := L = '  end';
end));
  System.Insert(Raro, Ls, Fin);
  Escribe(SPF, string.Join(#13#10, Ls));
  R := D(['command', 'set', 'path', SPF, 'component', 'Marco', 'prop', 'Width', 'value', '400']);
  Check('SP1 set Width del padre de uno de una clase sin paquete: de el, solo el ancho que ya tenia (ROJO sin el ' +
      'arreglo: el Caption y el Color de su sustituto, y el form no cargaba)', not Fallo(R) and
    Iguales(Bloque(SPF, 'Raro'), Cada(Raro, function(L: string): string
begin
  Result := L.Replace('298', '398');
end)) and Iguales(TJson.De(R)['othersWritten'].Textos, ['Raro: Width = 398']),
  Dice([Copy(R, 1, 400), Junta(Bloque(SPF, 'Raro'))]));
  R := D(['command', 'insert', 'path', SPF, 'classname', 'TEdit', 'component', 'Nuevo', 'parent', 'Marco', 'props',
    'TabOrder=0']);
  Check('SP2 insert delante en el tabulador: de el, solo su TabOrder', not Fallo(R) and
    Iguales(Bloque(SPF, 'Raro'), Cada(Raro, function(L: string): string
begin
  Result := L.Replace('298', '398').Replace('TabOrder = 1', 'TabOrder = 2');
end)), Dice([Copy(R, 1, 400), Junta(Bloque(SPF, 'Raro'))]));
  // E1: un form de los Samples, guardado por el IDE; sin ellos instalados, no se mide (y se dice) los Samples cuelgan del
  // BDSCOMMONDIR que pone el rsvars.bat del IDE (como test_designer_corpus)
  var Muestra := VariableDeRsvars(Srv, 'BDSCOMMONDIR') + '\Samples\Object Pascal\RTL\Tethering\BDShoppingList\VCL\Unit2.dfm';
  if TFile.Exists(Muestra) then
  begin
    var EXP := Jaula + '\explicit';
    CreaCarpeta(EXP);
    var Edfm := EXP + '\Unit2.dfm';
    EscribeCrudo(Edfm, Crudo(Muestra));
    EscribeCrudo(Edfm.Substring(0, Length(Edfm) - 4) + '.pas', Crudo(Muestra.Substring(0, Length(Muestra) - 4) + '.pas'));
    Antes := Cada(Bloque(Edfm, 'DBNavigator1'), function(L: string): string
begin
  Result := L.Trim;
end);
    R := D(['command', 'set', 'path', Edfm, 'component', 'DBNavigator1', 'prop', 'Hint', 'value', '''x''']);
    J := TJson.De(R);
    var Despues := Cada(Bloque(Edfm, 'DBNavigator1'), function(L: string): string
begin
  Result := L.Trim;
end);
    Check('E1 set Hint del DBNavigator alBottom de un form del IDE: sus Explicit* de la carga, enteras en loadRemoved ' +
        'con DSGN-203, y el bloque sin ninguna', MatchStr('ExplicitLeft = -2', Antes) and not Fallo(R) and
      MatchStr('Hint = ''x''', Despues) and not Alguno(Despues, function(const L: string): Boolean
begin
  Result := L.StartsWith('Explicit');
end) and Iguales(Ordena(J['loadRemoved'].Textos), Ordena(Cada(LosQue(Antes, function(const L: string): Boolean
begin
  Result := L.StartsWith('Explicit');
end), function(L: string): string
begin
  Result := L.Split([' ='])[0];
end))) and Es(J['loadNote'].Txt, SN_DESIGNER_CARGA_TAMBIEN_ESCRIBE_FMT), Dice([Copy(R, 1, 400), Junta(Antes), Junta(Despues)]));
  end
  else
  begin
    // NOTA al principio de la linea: run_all la recoge (no se pierde en silencio)
    Writeln(Format('NOTA E1 sin medir: no estan los Samples del IDE (%s)', [Muestra]));
  end;
end;

initialization
  Apunta('designer_otros_131', '1.31: el disenador escribe lo que un cambio hace en otros componentes', TDesignerOtros131);

end.
