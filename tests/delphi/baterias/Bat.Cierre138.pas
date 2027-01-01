unit Bat.Cierre138;

{ 1.38, la lista de cierre: lo que se sabia y estaba apuntado para "cuando se vea" (David, 23-dic-2026: "tenemos que dejar
  la 1.38 ya libres de agujeros conocidos y de cosas conocidas").

    L1 un insert SUELTO con un evento y, ademas, TabOrder, Align o Anchors: se guarda todo lo pedido (ROJO contra la 1.37: el
       evento no se puede poner sobre el form cargado, todo iba al texto, y el TabOrder perdia contra el soltado y los
       Anchors contra el Align). En los dos marcos
    L2 lo mismo con set: un evento junto a un Align y unos Anchors
    L3 una tanda de set con un evento y algo que mueve a otros: en una carga
    L4 VCL: set del alto Y el ancho de un panel alTop con un boton pegado a su derecha: el ancho no se queda, se dice, y el
       boton sigue en su sitio (ROJO contra la 1.37: fuera del panel; lo hace la propia VCL en modo diseno)
    L5 un form heredado y el nombre de un componente de su ancestro que NO tiene campo en la unidad: negado (DSGN-096), con
       insert, con items y con set Name (ROJO contra la 1.37: escrito, y el form ya no se abria)
    L5b ...y al reves (revisor de la 1.38): un insert SIN nombre en el ancestro no pone el que ya usa un form que hereda
       de el - directo, o un nieto listado antes que su padre - (ROJO contra la 1.37: Button1, y el que hereda no se crea)
    L6 dos botones de radio marcados en la misma llamada: del primero se dice que otro lo cambio despues (DSGN-278), no que
       Checked=True es "el valor que ya da su clase" (ROJO antes: DSGN-165). En insert y set items=, y en los dos marcos; lo
       que de verdad es el valor de la clase, y lo que coloca su propio Align, como siempre

  De tests\python\test_cierre_138.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  CLIC = '''
    procedure Clic(Sender: TObject);
    begin
      Tag := 1;
    end;
    ''';

type
  TCierre138 = class(TPrueba)
  strict private
    Dir: string;
    Hijo: string;
    function D(Kw: TJson): string;
    function Proyecto(const Nombre: string; const Kind: string; const Ext: string; const LaBase: TArray<TJson> = nil): string;
    function Bloque(const F: string; const Nombre: string): TArray<string>;
    procedure Dos(out ASale1: string; out ASale2: string);
    function DosTodo: TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCierre138.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TCierre138.D(Kw: TJson): string;
begin
  Result := Llama('delphi_designer', Con(Kw, []), 300);
end;

function TCierre138.Proyecto(const Nombre: string; const Kind: string; const Ext: string; const LaBase: TArray<TJson> = nil): string;
begin
  Dir := Jaula + '\' + Nombre;
  Llama('delphi_create', ['kind', Kind, 'name', 'App', 'dir', Dir]);
  var F := Dir + '\' + 'UMain' + Ext;
  var R := Llama('delphi_edit', ['path', Dir + '\UMain.pas', 'insert', 'metodo', 'inclass', 'TFormMain', 'visibility',
    'published', 'code', CLIC]);
  Check(Format('fixture: %s, con el metodo Clic', [Nombre]), not Fallo(R), Copy(R, 1, 300));
  for var It in LaBase do
  begin
    R := D(TJson.De(EnJson(Con(Dic(['command', 'insert', 'path', F]), It))));
    Check(Format('fixture: %s en %s', [It.Debe('component').Txt, Nombre]), not Fallo(R), Copy(R, 1, 300));
  end;
  Result := F;
end;

{ Las lineas propias de NOMBRE en el form: sin las de sus hijos. }
function TCierre138.Bloque(const F: string; const Nombre: string): TArray<string>;
begin
  var Fuera: TArray<string> := nil;
  var Dentro_ := False;
  var Hondo := 0;
  for var L in Lineas(TextoUtf8(F)) do
  begin
    var TLeido := L.Trim;
    if not Dentro_ then
    begin
      Dentro_ := TRegEx.Match(TLeido, '\A' + Format('(object|inherited|inline) %s:', [Nombre])).Success;
      Continue;
    end;
    if TRegEx.Match(TLeido, '\A' + '(object|inherited|inline) ').Success then
      Inc(Hondo)
    else if (TLeido = 'end') and (Hondo <> 0) then
      Dec(Hondo)
    else if TLeido = 'end' then
      Break
    else if Hondo = 0 then
      Fuera := Fuera + [TLeido];
  end;
  Result := Fuera;
end;

procedure TCierre138.Dos(out ASale1: string; out ASale2: string);
begin
  ASale1 := Crudo(Hijo);
  ASale2 := Crudo(Dir + '\UHijo.pas');
end;

function TCierre138.DosTodo: TArray<string>;
begin
  var V1: string;
  var V2: string;
  Dos(V1, V2);
  Result := [V1, V2];
end;

procedure TCierre138.Mide;
begin
  var SRV_ := Base + '\srv';
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  // L1
  var V := Proyecto('Vcl', 'project-vcl', '.dfm',
    [Dic(['classname', 'TButton', 'component', 'B1', 'props', 'Left=200;Top=200']),
    Dic(['classname', 'TButton', 'component', 'B2', 'props', 'Left=200;Top=240'])]);
  var R := D(Dic(['command', 'insert', 'path', V, 'classname', 'TButton', 'component', 'Primero', 'props',
    'OnClick=Clic;TabOrder=0;Align=alRight;Anchors=[akTop, akRight];Width=90']));
  var B := Bloque(V, 'Primero');
  Check('L1 VCL: insert con un evento, y el TabOrder, el Align, los Anchors y el ancho pedidos, todos escritos (ROJO ' +
      'contra la 1.37: el TabOrder y los Anchors se perdian)', not Fallo(R) and MatchStr('OnClick = Clic', B) and
    MatchStr('TabOrder = 0', B) and MatchStr('Align = alRight', B) and MatchStr('Anchors = [akTop, akRight]', B) and
    MatchStr('Width = 90', B), Dice([Junta(B), Copy(R, 1, 400)]));
  Check('L1 ...y los otros dos, detras en el tabulador, sin repetir', MatchStr('TabOrder = 1', Bloque(V, 'B1')) and
    MatchStr('TabOrder = 2', Bloque(V, 'B2')), Dice([Junta(Bloque(V, 'B1')), Junta(Bloque(V, 'B2'))]));
  var F_2 := Proyecto('Fmx', 'project-fmx', '.fmx',
    [Dic(['classname', 'TButton', 'component', 'B1', 'props', 'Position.X=200;Position.Y=200']),
    Dic(['classname', 'TButton', 'component', 'B2', 'props', 'Position.X=200;Position.Y=240'])]);
  R := D(Dic(['command', 'insert', 'path', F_2, 'classname', 'TButton', 'component', 'Primero', 'props',
    'OnClick=Clic;TabOrder=0;Align=Bottom;Visible=False;Text=''x''']));
  B := Bloque(F_2, 'Primero');
  Check('L1 FMX: insert con un evento y el TabOrder pedido, escrito', not Fallo(R) and MatchStr('OnClick = Clic', B) and
    MatchStr('TabOrder = 0', B) and MatchStr('Align = Bottom', B) and MatchStr('Visible = False', B),
    Dice([Junta(B), Copy(R, 1, 400)]));
  Check('L1 FMX: ...alineado de verdad (puesto en su orden, antes de ocultarlo), no en 10,10',
    not MatchStr('Position.Y = 10.000000000000000000', B) and Alguno(B, function(const X: string): Boolean
begin
  Result := X.StartsWith('Size.Width = ');
end), Junta(B));
  // L2
  R := D(Dic(['command', 'set', 'path', V, 'component', 'B2', 'props',
    'OnClick=Clic;Align=alLeft;Anchors=[akLeft, akBottom]']));
  B := Bloque(V, 'B2');
  Check('L2 VCL: set con un evento, un Align y unos Anchors: los tres (ROJO contra la 1.37: sin los Anchors)',
    not Fallo(R) and MatchStr('OnClick = Clic', B) and MatchStr('Align = alLeft', B) and
    MatchStr('Anchors = [akLeft, akBottom]', B), Dice([Junta(B), Copy(R, 1, 400)]));
  // L3
  var T := Proyecto('Tanda', 'project-fmx', '.fmx',
    [Dic(['classname', 'TPanel', 'component', 'Arriba', 'props', 'Align=Top;Size.Height=40']),
    Dic(['classname', 'TPanel', 'component', 'Resto', 'props', 'Align=Client']),
    Dic(['classname', 'TButton', 'component', 'Bot', 'parent', 'Arriba'])]);
  var P0 := PasadasDelAyudante(SRV_);
  R := D(Dic(['command', 'set', 'path', T, 'items',
    Lista([Obj(['component', 'Bot', 'props', 'OnClick=Clic;Tag=3']),
    Obj(['component', 'Arriba', 'prop', 'Size.Height', 'value', '60'])])]));
  var N := PasadasDelAyudante(SRV_) - P0;
  var J := TJson.De(R);
  // las pasadas del ayudante, no lo que el servidor dice de si mismo: con el evento y sin el, y el form de antes
  Check(Format('L3 una tanda de set con un evento y algo que mueve a otros: junta (%d pasadas), y lo movido dicho una vez',
    [N]), not Fallo(R) and (0 < N) and (N <= 3) and Es(J['note'].Txt, SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT) and
    Alguno(J['othersWritten'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Resto: ');
end), Dice([N, Copy(R, 1, 700)]));
  Check('L3 ...con las dos escritas', MatchStr('OnClick = Clic', Bloque(T, 'Bot')) and
    MatchStr('Tag = 3', Bloque(T, 'Bot')) and MatchStr('Size.Height = 60.000000000000000000', Bloque(T, 'Arriba')),
    Dice([Junta(Bloque(T, 'Bot')), Junta(Bloque(T, 'Arriba'))]));
  // L4
  var A := Proyecto('Ancho', 'project-vcl', '.dfm',
    [Dic(['classname', 'TPanel', 'component', 'Cab', 'props', 'Align=alTop;Height=40']),
    Dic(['classname', 'TButton', 'component', 'Der', 'parent', 'Cab', 'props', 'Left=500;Top=8;Anchors=[akTop, akRight]']),
    Dic(['classname', 'TMemo', 'component', 'Resto', 'props', 'Align=alClient'])]);
  var Ancho := ElPrimero(Bloque(A, 'Cab'), function(const X: string): Boolean
begin
  Result := X.StartsWith('Width = ');
end);
  R := D(Dic(['command', 'set', 'path', A, 'component', 'Cab', 'props', 'Height=60;Width=800']));
  J := TJson.De(R);
  Check('L4 el alto se cambia, el ancho no se queda y el boton de la derecha sigue en su sitio (ROJO contra la 1.37)',
    not Fallo(R) and MatchStr('Height = 60', Bloque(A, 'Cab')) and MatchStr(Ancho, Bloque(A, 'Cab')) and
    MatchStr('Left = 500', Bloque(A, 'Der')), Dice([Junta(Bloque(A, 'Cab')), Junta(Bloque(A, 'Der')), Copy(R, 1, 500)]));
  var PorProp := PorClave(J['props'].Lista, 'prop');
  Check('L4 ...y la respuesta dice de Width con que valor se quedo, y nada del boton',
    (PorProp['Width']['storedAs'].Txt = Ancho.Substring(8)) and not PorProp['Height'].Trae('storedAs') and
    not Alguno(J['othersWritten'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Der:');
end), Copy(R, 1, 700));
  Check('L4 ...con el vecino recolocado', Alguno(J['othersWritten'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Resto:');
end) and MatchStr('Top = 60', Bloque(A, 'Resto')), Junta(Bloque(A, 'Resto')));
  // L5
  var H := Proyecto('Hereda', 'project-vcl', '.dfm',
    [Dic(['classname', 'TButton', 'component', 'ConCampo']), Dic(['classname', 'TButton', 'component', 'SinCampo'])]);
  Dir := ExtractFileDir(H);
  var Pas := Crudo(Dir + '\UMain.pas');
  var Sin := TRegEx.Replace(Pas, '\r?\n *SinCampo: TButton;', '');
  EscribeCrudo(Dir + '\UMain.pas', Sin);
  Check('fixture: SinCampo, en el form y no en la clase', (Sin <> Pas) and TextoUtf8(H).Contains('SinCampo'));
  EscribeCrudo(Dir + '\UHijo.pas', AUtf8(string.Join(#13#10,
    ['unit UHijo;', '', 'interface', '', 'uses', '  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, UMain;', '', 'type',
    '  TFormHijo = class(TFormMain)', '  private', '  public', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.',
    ''])));
  Hijo := Dir + '\UHijo.dfm';
  EscribeCrudo(Hijo, AUtf8(string.Join(#13#10, ['inherited FormHijo: TFormHijo', '  Caption = ''FormHijo''', 'end', ''])));
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dir + '\App.dproj', 'path', 'UHijo.pas']);
  Check('fixture: el form que hereda, en el proyecto', not Fallo(R), Copy(R, 1, 300));
  R := D(Dic(['command', 'insert', 'path', Hijo, 'classname', 'TEdit', 'component', 'Propio']));
  Check('fixture: uno propio, con otro nombre, si', not Fallo(R), Copy(R, 1, 300));
  var Antes := DosTodo;
  for var Nombre in ['ConCampo', 'SinCampo'] do
  begin
    var LosQue1: TArray<string> := ['insert', 'items', 'set Name'];
    var LosKw1: TArray<TJson> := [Dic(['command', 'insert', 'classname', 'TEdit', 'component', Nombre]),
      Dic(['command', 'insert', 'items', Lista([Obj(['classname', 'TEdit', 'component', Nombre.ToUpper]),
      Obj(['classname', 'TLabel'])])]), Dic(['command', 'set', 'component', 'Propio', 'prop', 'Name', 'value', Nombre])];
    for var N1 := 0 to 2 do
    begin
      var Que := LosQue1[N1];
      var Kw := LosKw1[N1];
      R := D(TJson.De(EnJson(Con(Dic(['path', Hijo]), Kw))));
      Check(Format('L5 %s con el nombre %s, de un componente del ancestro: negado, nada escrito', [Que, Nombre]),
        Es(R, SR_DESIGNER_NOMBRE_OCUPADO_FMT) and Iguales(DosTodo, Antes), Copy(R, 1, 300));
    end;
  end;
  // L5b al reves: el nombre que pone el SERVIDOR en el ancestro no es el de un form que hereda de el. El nieto va en el
  // proyecto ANTES que su padre: su clase entra en la familia en la segunda pasada
  R := D(Dic(['command', 'insert', 'path', Hijo, 'classname', 'TButton', 'component', 'Button1']));
  Check('fixture: Button1, en el form que hereda', not Fallo(R), Copy(R, 1, 300));
  var LosUnidad2: TArray<string> := ['UNieto', 'UHijoDos'];
  var LosClase2: TArray<string> := ['TFormNieto', 'TFormHijoDos'];
  var LosPadre2: TArray<string> := ['TFormHijoDos', 'TFormMain'];
  var LosUsa2: TArray<string> := ['UHijoDos', 'UMain'];
  var LosCuerpo2: TArray<TArray<string>> := [['  object Button2: TButton', '    Left = 8', '    Top = 8', '    Width = 75',
    '    Height = 25', '  end'], nil];
  for var N2 := 0 to 1 do
  begin
    var Unidad := LosUnidad2[N2];
    var Clase := LosClase2[N2];
    var Padre := LosPadre2[N2];
    var Usa := LosUsa2[N2];
    var Cuerpo := LosCuerpo2[N2];
    var Pas_: TArray<string> := [Format('unit %s;', [Unidad]), '', 'interface', '', 'uses',
      Format('  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, %s;', [Usa]), '', 'type',
      Format('  %s = class(%s)', [Clase, Padre])];
    if Cuerpo <> nil then
      Pas_ := Pas_ + ['    Button2: TButton;'];
    Pas_ := Pas_ + ['  private', '  public', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.', ''];
    EscribeCrudo(Dir + '\' + Unidad + '.pas', AUtf8(string.Join(#13#10, Pas_)));
    var Dfm_: TArray<string> := [Format('inherited %s: %s', [Clase.Substring(1), Clase])];
    Dfm_ := Dfm_ + Cuerpo + ['end', ''];
    EscribeCrudo(Dir + '\' + Unidad + '.dfm', AUtf8(string.Join(#13#10, Dfm_)));
    R := Llama('delphi_config', ['command', 'add-unit', 'project', Dir + '\App.dproj', 'path', Unidad + '.pas']);
    Check(Format('fixture: %s, en el proyecto', [Unidad]), not Fallo(R), Copy(R, 1, 300));
  end;
  var Dpr := TextoUtf8(Dir + '\App.dpr');
  Check('fixture: el nieto, listado antes que su padre, y los dos con su form', (0 < Dpr.IndexOf('UNieto.pas')) and
    (Dpr.IndexOf('UNieto.pas') < Dpr.IndexOf('UHijoDos.pas')) and Dpr.Contains('{FormNieto}') and
    Dpr.Contains('{FormHijoDos}'), Copy(Dpr, 1, 600));
  R := D(Dic(['command', 'insert', 'path', H, 'classname', 'TButton']));
  Check('L5b insert sin nombre en el ancestro: ni el Button1 del que hereda ni el Button2 del nieto (ROJO: Button1)',
    TJson.De(R)['inserted'].Txt = 'Button3', Copy(R, 1, 300));
  R := D(Dic(['command', 'insert', 'path', H, 'items', Lista([Obj(['classname', 'TButton']), Obj(['classname', 'TButton'])])]));
  Check('L5b ...y dos en una tanda, los siguientes', Iguales(TJson.De(R)['inserted'].Textos, ['Button4', 'Button5']),
    Copy(R, 1, 300));
  // L6
  var Filas3: TArray<TArray<string>> := [
    ['VCL', 'project-vcl', '.dfm', 'Checked', ''],
    ['FMX', 'project-fmx', '.fmx', 'IsChecked', 'GroupName=g;']];
  for var Fila in Filas3 do
  begin
    var Marco := Fila[0];
    var Kind := Fila[1];
    var Ext := Fila[2];
    var Marcado := Fila[3];
    var Juego := Fila[4];
    var R_2 := Proyecto('Radio' + Marco, Kind, Ext);
    R := D(Dic(['command', 'insert', 'path', R_2, 'items',
      Lista([Obj(['classname', 'TRadioButton', 'component', 'Uno', 'props', Juego +
      Format('%s=True;Visible=True', [Marcado])]), Obj(['classname', 'TRadioButton', 'component', 'Dos', 'props', Juego +
      Format('%s=True', [Marcado])])])]));
    var De := PorClave(TJson.De(R)['items'].Lista, 'inserted');
    var Uno := PorClave(De['Uno']['props'].Lista, 'prop');
    var Segundo := PorClave(De['Dos']['props'].Lista, 'prop');
    var Linea := Format('%s = True', [Marcado]);
    Check(Format('L6 %s insert items=: marcado queda solo el segundo', [Marco]), not Fallo(R) and
      not MatchStr(Linea, Bloque(R_2, 'Uno')) and MatchStr(Linea, Bloque(R_2, 'Dos')),
      Dice([Junta(Bloque(R_2, 'Uno')), Junta(Bloque(R_2, 'Dos')), Copy(R, 1, 400)]));
    Check(Format('L6 %s ...y del primero se dice que otro lo cambio despues', [Marco]),
      Es(Uno[Marcado]['notStored'].Txt, SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT), Copy(R, 1, 900));
    Check(Format('L6 %s ...del Visible=True, que es el valor de su clase', [Marco]),
      Es(Uno['Visible']['notStored'].Txt, SN_DESIGNER_IDE_NO_GUARDA_FMT), Uno.Txt);
    Check(Format('L6 %s ...y del segundo, nada', [Marco]), Segundo.Trae(Marcado) and
      not Segundo[Marcado].Trae('notStored'), Segundo.Txt);
    R := D(Dic(['command', 'set', 'path', R_2, 'items',
      Lista([Obj(['component', 'Dos', 'prop', Marcado, 'value', 'True']),
      Obj(['component', 'Uno', 'prop', Marcado, 'value', 'True']), Obj(['component', 'Dos', 'prop', 'Tag', 'value', '4'])])]));
    Check(Format('L6 %s set items=: el que ya estaba marcado, y otro despues: queda el ultimo, y se dice', [Marco]),
      not Fallo(R) and MatchStr(Linea, Bloque(R_2, 'Uno')) and not MatchStr(Linea, Bloque(R_2, 'Dos')) and
      MatchStr('Tag = 4', Bloque(R_2, 'Dos')) and Es(R, SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT) and
      not Es(R, SN_DESIGNER_IDE_NO_GUARDA_FMT), Dice([Junta(Bloque(R_2, 'Uno')), Junta(Bloque(R_2, 'Dos')), Copy(R, 1, 900)]));
    // (dirigido de Hermes de la 1.38: el primero decia tambien "Nothing was written: already loads with what was asked")
    R := D(Dic(['command', 'set', 'path', R_2, 'items',
      Lista([Obj(['component', 'Dos', 'prop', Marcado, 'value', 'True']),
      Obj(['component', 'Uno', 'prop', Marcado, 'value', 'True'])])]));
    De := PorClave(TJson.De(R)['items'].Lista, 'set');
    Check(Format('L6 %s ...y el que otro deshace, que queda como estaba: lo cambio otro, y no ademas "ya estaba" (ROJO)',
      [Marco]), not Fallo(R) and Es(De['Dos'].Txt, SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT) and
      not Es(De['Dos'].Txt, SN_DESIGNER_NADA_CAMBIA_FMT) and Es(De['Uno'].Txt, SN_DESIGNER_NADA_CAMBIA_FMT), Copy(R, 1, 1200));
    // el ancho de uno que coloca su propio Align no lo cambia otro
    R := D(Dic(['command', 'insert', 'path', R_2, 'items',
      Lista([Obj(['classname', 'TPanel', 'component', 'P1', 'props',
      Format('Align=%s;Width=50', [IfThen((Marco = 'VCL'), 'alTop', 'Top')])]),
      Obj(['classname', 'TPanel', 'component', 'P2', 'props',
      Format('Align=%s', [IfThen((Marco = 'VCL'), 'alTop', 'Top')])])])]));
    Check(Format('L6 %s ...y el ancho de un alineado arriba, por su Align y no por otro', [Marco]), not Fallo(R) and
      (Es(R, SN_DESIGNER_IDE_GUARDA_OTRO_FMT) = (Marco = 'VCL')) and NoEs(R, SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT),
      Copy(R, 1, 900));
  end;
end;

initialization
  Apunta('cierre_138', '1.38: la lista de cierre', TCierre138);

end.
