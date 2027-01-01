unit Bat.SetJuntas135;

{ 1.35 (F2 del campo): una tanda de set con items se juzga en UNA carga del form si da lo mismo.

  Informe de campo (16-dic-2026, servidor 1.34.0): 380 controles con la misma propiedad de texto en 10 .fmx, a 13 s
  por entrada en la VM y tandas de 2. Medido aqui en un frame de 747 componentes: cada entrada costaba 2 pasadas del
  ayudante del IDE (el juicio con lo puesto y el de sin), el 85-90 % de la llamada. Ahora PoneJuntos juzga la tanda
  entera con UNA pasada con lo puesto y, si hace falta, otra sin; y solo vale si da LO MISMO que una detras de otra,
  lo que se mide y no se supone: nada en otros componentes, nada del setter en su bloque ademas de lo puesto. Si no,
  la de siempre, una detras de otra.

  El juez de "lo mismo" en esta bateria: la MISMA tanda hecha con sets sueltos, uno detras de otro, desde el mismo
  fichero, deja el fichero IDENTICO byte a byte.

    J1 tanda de componentes independientes: DSGN-255 (juntas), 2 pasadas del ayudante como mucho (los sueltos, 2 cada
       uno), y el fichero igual que con los sueltos (ROJO contra la 1.34: DSGN-221 y 2 pasadas por entrada)
    J2 (1.38, R5: cuatro informes de campo en un dia) tanda de tamanos en la que una mueve a otro (el alto de un alTop
       realinea al alClient): tambien en UNA carga (DSGN-277), el vecino en othersWritten de la TANDA, y el fichero igual
       que con los sueltos (ROJO contra la 1.37: DSGN-221 y 2 pasadas por entrada)
    J3 una entrada que no cambia nada y otra que si: juntas, la primera dice que no cambia, y el fichero igual
    J4 (1.38) el mismo componente en dos entradas, como lo mandan los modelos locales: en UNA carga (DSGN-255), y el
       fichero igual que con los sueltos. La MISMA propiedad dos veces, no: una detras de otra, y dice por que
    J5 una negada por la tabla: la negativa de siempre (entrada 2 de 2) y el fichero byte a byte
    J6 (guarda, regla 7) set de una y una tanda de UNA entrada, como antes (DSGN-221 en la de una)
    J7 una cuyo setter escribe MAS en su propio bloque (el Caption largo de un TLabel con AutoSize le cambia el Width):
       la de siempre (DSGN-221), nada en otros, y el fichero igual que con los sueltos - el paso 7 de PoneJuntos, que
       ninguna recorria (en J1 el Caption del rotulo no cambiaba nada; revisor de baterias de la 1.35)
    J8 (1.38) una con texto y algo que mueve a otros: juntas desde la 1.41 si el texto, el solo, no mueve nada (3 pasadas:
       con lo puesto, sin nada y con los textos solos); si mueve, una detras de otra, T3 de alineados_141
    J9 (1.38) una nota que se repite va ENTERA la primera vez y despues solo su codigo
    J10 (1.38, revisor) un valor que el form no se queda (el Width de un panel alTop) y que al ponerse mueve a otro (su boton
        de la derecha): el fichero de los sueltos, con el boton en su sitio (la primera version lo dejaba fuera del panel)
    J11 (1.38, revisor) dos Align de la VCL: el fichero de los sueltos, con sus Explicit*
    J12 (1.38, informe de campo del 26-dic) los eventos del propio form (OnCreate) con los de sus botones: sueltos los suyos y
       juntos los demas; con otra propiedad suya, una detras de otra; un metodo que no esta, la negativa de siempre

  De tests\python\test_set_juntas_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSetJuntas135 = class(TPrueba)
  strict private
    SRV_: string;
    function D(const Kw: array of const): string;
    function RaizDel(const F: string): TArray<string>;
    function Pasadas: Integer;
    procedure TandaYSueltos(out ASale1: string; out ASale2: Integer; out ASale3: string; out ASale4: Integer; out ASale5: string; const F: string; const Items: TArray<TJson>);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TSetJuntas135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TSetJuntas135.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ (nombre, clase) del form }
function TSetJuntas135.RaizDel(const F: string): TArray<string>;
begin
  Result := Cada((EnDos(Lineas(TextoUtf8(F))[0], ' ')[1]).Split([':']), function(X: string): string
begin
  Result := X.Trim;
end);
end;

function TSetJuntas135.Pasadas: Integer;
begin
  Result := PasadasDelAyudante(SRV_);
end;

{ La tanda por items y la MISMA con sets sueltos, cada una desde el mismo fichero: (respuesta de la tanda, pasadas de la tanda, fichero tras la tanda, pasadas de los sueltos, fichero tras los sueltos). }
procedure TSetJuntas135.TandaYSueltos(out ASale1: string; out ASale2: Integer; out ASale3: string; out ASale4: Integer; out ASale5: string; const F: string; const Items: TArray<TJson>);
begin
  var Inicio := Crudo(F);
  var P0 := Pasadas;
  var R := D(['command', 'set', 'path', F, 'items', ListaJson(Items)]);
  var P1 := Pasadas;
  var TrasTanda := Crudo(F);
  // el fichero de antes, con OTRA marca de tiempo que la que recuerda el servidor
  Sleep(1100);
  EscribeCrudo(F, Inicio);
  for var E in Items do
  begin
    if E.Trae('props') then
      D(['command', 'set', 'path', F, 'component', E.Debe('component').Copia, 'props', E.Debe('props').Copia])
    else
      D(['command', 'set', 'path', F, 'component', E.Debe('component').Copia, 'prop', E.Debe('prop').Copia, 'value',
        E.Debe('value').Copia]);
  end;
  var P2 := Pasadas;
  var TrasSueltos := Crudo(F);
  ASale1 := R;
  ASale2 := P1 - P0;
  ASale3 := TrasTanda;
  ASale4 := P2 - P1;
  ASale5 := TrasSueltos;
end;

procedure TSetJuntas135.Mide;
begin
  var VCL := Jaula + '\vcl';
  SRV_ := Base + '\srv';
  CreaCarpeta(VCL);
  // tambien si algo lanza a mitad (revisor de la 1.35)
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ju', 'dir', VCL]);
  var F_2 := Ficheros(VCL, '*.dfm')[0];
  var R := D(['command', 'insert', 'path', F_2, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Cabecera', 'props', 'Align=alTop;Height=41']),
    Obj(['classname', 'TMemo', 'component', 'Cuerpo', 'props', 'Align=alClient']),
    Obj(['classname', 'TButton', 'component', 'Boton', 'parent', 'Cabecera']),
    Obj(['classname', 'TEdit', 'component', 'Uno', 'parent', 'Cabecera', 'props', 'Left=100']),
    Obj(['classname', 'TEdit', 'component', 'Dos', 'parent', 'Cabecera', 'props', 'Left=240']),
    Obj(['classname', 'TLabel', 'component', 'Rotulo', 'parent', 'Cabecera', 'props', 'Left=380'])])]);
  Check('fixture: un alTop con un boton, dos edits y un rotulo dentro, y un alClient', not Fallo(R) and
    TalCual(F_2).Contains('object Rotulo: TLabel'), Copy(R, 1, 300));
  // J1
  var Pt: Integer;
  var Ft: string;
  var Ps: Integer;
  var Fs: string;
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Uno', 'prop', 'Text', 'value', '''uno''']),
    Dic(['component', 'Dos', 'prop', 'Hint', 'value', '''dos''']),
    Dic(['component', 'Rotulo', 'prop', 'Caption', 'value', '''Rotulo''']),
    Dic(['component', 'Boton', 'props', 'Caption=''Ok'';Hint=''h'''])]);
  Check('J1 tanda de componentes independientes: juntas (DSGN-255) en 2 pasadas del ayudante como mucho (los sueltos, 2 ' +
      'cada uno), y el fichero IDENTICO al de los sueltos (ROJO contra la 1.34: DSGN-221, 2 por entrada)', not Fallo(R) and
    Es(R, SN_DESIGNER_SET_ITEMS_JUNTAS_FMT) and (1 <= Pt) and (Pt <= 2) and (Ps >= 4 * 2) and (Ft = Fs) and
    Ft.Contains('Text = ''uno'''), Dice([Copy(R, 1, 400), Pt, Ps, (Ft = Fs)]));
  // J2
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Cabecera', 'prop', 'Height', 'value', '80']),
    Dic(['component', 'Uno', 'props', 'Left=110;Top=9']), Dic(['component', 'Dos', 'prop', 'Width', 'value', '90'])]);
  var J := TJson.De(R);
  var Otros := J['othersWritten'];
  Check('J2 una mueve a otro (el alto del alTop realinea al alClient): en UNA carga (DSGN-277, 2 pasadas como mucho), ' +
      'el vecino en othersWritten de la tanda, y el fichero IDENTICO al de los sueltos (ROJO contra la 1.37)',
    not Fallo(R) and Es(J['note'].Txt, SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT) and (1 <= Pt) and (Pt <= 2) and
    Alguno(Otros.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Cuerpo:');
end) and Es(J['othersNote'].Txt, SN_DESIGNER_EN_OTROS) and not Alguno(J['items'].Textos, function(const It: string): Boolean
begin
  Result := It.Contains('othersWritten');
end) and (Ft = Fs) and Ft.Contains('Height = 80'), Dice([Copy(R, 1, 700), Pt, Ps, (Ft = Fs)]));
  // J3
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Uno', 'prop', 'Text', 'value', '''uno''']),
    Dic(['component', 'Dos', 'prop', 'Text', 'value', '''tres'''])]);
  J := TJson.De(R);
  var Items := J['items'];
  Check('J3 una que no cambia nada y otra que si: juntas, la primera dice que no cambia, y el fichero IDENTICO',
    not Fallo(R) and Es(R, SN_DESIGNER_SET_ITEMS_JUNTAS_FMT) and (Length(Items.Lista) = 2) and
    Es(Items.Debe('[0]')['note'].Txt, SN_DESIGNER_NADA_CAMBIA_FMT) and (Ft = Fs) and Ft.Contains('Text = ''tres'''),
    Dice([Copy(R, 1, 500), (Ft = Fs)]));
  // J4
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Uno', 'prop', 'Hint', 'value', '''a''']),
    Dic(['component', 'Uno', 'prop', 'Text', 'value', '''b'''])]);
  J := TJson.De(R);
  Check('J4 el mismo componente en dos entradas: en UNA carga (DSGN-255), UNA vez en items con las dos propiedades, y ' +
      'el fichero IDENTICO al de los sueltos (ROJO contra la 1.37: DSGN-221)', not Fallo(R) and
    Es(J['note'].Txt, SN_DESIGNER_SET_ITEMS_JUNTAS_FMT) and Iguales(J['set'].Textos, ['Uno']) and
    Iguales(Cada(J.Debe('items').Debe('[0]').Debe('props').Lista, function(const P: TJson): string
begin
  Result := P.Debe('prop').Txt;
end), ['Hint', 'Text']) and (Ft = Fs) and Ft.Contains('Text = ''b'''), Dice([Copy(R, 1, 500), (Ft = Fs)]));
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Dos', 'prop', 'Width', 'value', '95']),
    Dic(['component', 'Dos', 'prop', 'Width', 'value', '97'])]);
  J := TJson.De(R);
  Check('J4 ...y la MISMA propiedad dos veces: una detras de otra (DSGN-221), diciendo por que, y queda la segunda',
    not Fallo(R) and Es(J['note'].Txt, SN_DESIGNER_SET_ITEMS_FMT) and
    R.Contains(TrozosDeFormato(SF_DESIGNER_TANDA_DOS_VECES)[0]) and (Ft = Fs) and Ft.Contains('Width = 97'),
    Dice([Copy(R, 1, 700), (Ft = Fs)]));
  // J5
  var Antes := Crudo(F_2);
  R := D(['command', 'set', 'path', F_2, 'items',
    Lista([Obj(['component', 'Uno', 'prop', 'Text', 'value', '''x''']),
    Obj(['component', 'Dos', 'prop', 'NoExisteEsta', 'value', '1'])])]);
  // (desde el primer numero: la etiqueta del trozo 0 dice DENIED y la del servidor, la de su clase)
  Check('J5 una negada por la tabla: la negativa de siempre (entrada 2 de 2) y el fichero byte a byte', Fallo(R) and
    Abre(R, SR_DESIGNER_ITEMS_ENTRADA_FMT) and R.Contains('2' +
    TrozoDeFormato(SR_DESIGNER_ITEMS_ENTRADA_FMT, 1, [IntToStr(2)])) and (Crudo(F_2) = Antes), Copy(R, 1, 400));
  // J7
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Rotulo', 'prop', 'Caption', 'value',
    '''Un rotulo bastante mas largo que el de antes''']), Dic(['component', 'Uno', 'prop', 'Hint', 'value', '''j7'''])]);
  J := TJson.De(R);
  var DeOtros := Dentro(J['items'].Lista, 'othersWritten');
  Check('J7 una cuyo setter escribe mas en su bloque (el Width de un TLabel con AutoSize): la de siempre (DSGN-221), ' +
      'nada en otros, y el fichero IDENTICO al de los sueltos', not Fallo(R) and Es(R, SN_DESIGNER_SET_ITEMS_FMT) and
    (DeOtros = nil) and (Ft = Fs) and Ft.Contains('Un rotulo bastante'), Dice([Copy(R, 1, 600), (Ft = Fs)]));
  // J8
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Uno', 'prop', 'Text', 'value', '''mezcla''']),
    Dic(['component', 'Cabecera', 'prop', 'Height', 'value', '70'])]);
  J := TJson.De(R);
  Check('J8 un texto que no mueve nada y algo que mueve a otros: juntas (DSGN-277) en 3 pasadas del ayudante como mucho, ' +
      'y el fichero IDENTICO al de los sueltos (ROJO contra la 1.40.0: DSGN-221)', not Fallo(R) and
    Es(J['note'].Txt, SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT) and (1 <= Pt) and (Pt <= 3) and (Ft = Fs) and
    Ft.Contains('Text = ''mezcla'''), Dice([Cola(R, 700), Pt, Ps, (Ft = Fs)]));
  // J9
  R := D(['command', 'set', 'path', F_2, 'items',
    Lista([Obj(['component', 'Uno', 'prop', 'TabStop', 'value', 'True']),
    Obj(['component', 'Dos', 'prop', 'TabStop', 'value', 'True']),
    Obj(['component', 'Boton', 'prop', 'TabStop', 'value', 'True']),
    Obj(['component', 'Boton', 'prop', 'Width', 'value', '81'])])]);
  var Notas := Cada(LosQue(Dentro(TJson.De(R)['items'].Lista, 'props'), function(const P: TJson): Boolean
begin
  Result := P['notStored'].Algo;
end), function(const P: TJson): string
begin
  Result := P['notStored'].Txt;
end);
  Check('J9 la misma nota en tres entradas: entera la primera vez y despues solo su codigo (ROJO contra la 1.37: tres)',
    (Length(Notas) = 3) and Todos(Notas, function(const N: string): Boolean
begin
  Result := Es(N, SN_DESIGNER_IDE_NO_GUARDA_FMT);
end) and (Length(Notas[0]) > 100) and Todos(Copy(Notas, 1, MaxInt), function(const N: string): Boolean
begin
  Result := (Length(N) < 60);
end), Dice([Junta(Notas), Copy(R, 1, 300)]));
  // J10
  R := D(['command', 'insert', 'path', F_2, 'classname', 'TButton', 'component', 'Derecha', 'parent', 'Cabecera', 'props',
    'Left=300;Top=8;Width=60;Height=22;Anchors=[akTop, akRight]']);
  Check('J10 (fixture) un boton pegado a la derecha del panel alTop', not Fallo(R), Copy(R, 1, 300));
  Antes := Crudo(F_2);
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Cabecera', 'prop', 'Width', 'value', '900']),
    Dic(['component', 'Uno', 'prop', 'Tag', 'value', '2'])]);
  J := TJson.De(R);
  Check('J10 un valor que el form no se queda y que mueve a otro: como los sueltos, con el boton en su sitio, y la nota ' +
      'dice cual', (Ft = Fs) and Ft.Contains('Left = 300') and Es(J['note'].Txt, SN_DESIGNER_SET_ITEMS_FMT) and
    J['note'].Txt.Contains('Cabecera.Width'), Dice([Cola(R, 600), (Ft = Fs), Cola(Ft, 1200)]));
  EscribeCrudo(F_2, Antes);
  // J11
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Cuerpo', 'prop', 'Align', 'value', 'alLeft']),
    Dic(['component', 'Uno', 'prop', 'Align', 'value', 'alBottom'])]);
  Check('J11 dos Align de la VCL: el fichero de los sueltos', not Fallo(R) and (Ft = Fs) and (Ft <> Antes),
    Dice([Cola(R, 600), (Ft = Fs)]));
  Sleep(1100);
  EscribeCrudo(F_2, Antes);
  // J12
  for var M in ['Abre', 'Ensena', 'Pulsa'] do
  begin
    R := Llama('delphi_edit', ['path', F_2.Substring(0, Length(F_2) - 4) + '.pas', 'insert', 'metodo', 'inclass',
      RaizDel(F_2)[1], 'visibility', 'published', 'code',
      Format('procedure %s(Sender: TObject);'#10'begin'#10'  Tag := 1;'#10'end;', [M])]);
    Check(Format('fixture: el metodo %s', [M]), not Fallo(R), Copy(R, 1, 300));
  end;
  var Raiz := RaizDel(F_2)[0];
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', 'Boton', 'prop', 'OnClick', 'value', 'Pulsa']),
    Dic(['component', Raiz, 'prop', 'OnCreate', 'value', 'Abre']),
    Dic(['component', 'Uno', 'props', 'Text=''x'';OnChange=Pulsa']),
    Dic(['component', 'Dos', 'prop', 'OnChange', 'value', 'Pulsa']),
    Dic(['component', Raiz, 'prop', 'OnShow', 'value', 'Ensena'])]);
  J := TJson.De(R);
  Check('J12 los eventos del propio form con los de los demas: juntas (DSGN-255) en 6 pasadas como mucho, cada uno en ' +
      'su sitio de la respuesta y el fichero de los sueltos (ROJO sin el arreglo: 3 por entrada)', not Fallo(R) and
    Es(R, SN_DESIGNER_SET_ITEMS_JUNTAS_FMT) and (1 <= Pt) and (Pt <= 6) and (Ps >= 10) and (Ft = Fs) and
    Iguales(J['set'].Textos, ['Boton', Raiz, 'Uno', 'Dos']) and Ft.Contains('OnShow = Ensena') and
    Ft.Contains('OnCreate = Abre'), Dice([Copy(R, 1, 500), Pt, Ps, (Ft = Fs)]));
  TandaYSueltos(R, Pt, Ft, Ps, Fs, F_2, [Dic(['component', Raiz, 'props', 'OnShow=nil;Width=700']),
    Dic(['component', 'Uno', 'prop', 'Text', 'value', '''y'''])]);
  Check('J12 (guarda) la raiz con su tamano ademas: una detras de otra, y el fichero de los sueltos', not Fallo(R) and
    Es(R, SN_DESIGNER_SET_ITEMS_FMT) and (Ft = Fs) and not Ft.Contains('OnShow') and Ft.Contains('Text = ''y'''),
    Dice([Copy(R, 1, 500), (Ft = Fs)]));
  var Con_ := Crudo(F_2);
  R := D(['command', 'set', 'path', F_2, 'items',
    Lista([Obj(['component', Raiz, 'prop', 'OnCreate', 'value', 'NoEsta']),
    Obj(['component', 'Uno', 'prop', 'Text', 'value', '''z'''])])]);
  Check('J12 (guarda) un metodo que no esta: la negativa de siempre, con su entrada, y nada escrito',
    Abre(R, SR_DESIGNER_ITEMS_ENTRADA_FMT) and R.Contains('NoEsta') and (Crudo(F_2) = Con_), Copy(R, 1, 400));
  // J6 (guarda, regla 7)
  var R1 := D(['command', 'set', 'path', F_2, 'component', 'Uno', 'prop', 'Hint', 'value', '''g''']);
  var R2 := D(['command', 'set', 'path', F_2, 'items', Lista([Obj(['component', 'Dos', 'prop', 'Hint', 'value', '''g2'''])])]);
  var J1 := TJson.De(R1);
  Check('J6 (guarda) set de una propiedad y una tanda de UNA entrada, como antes (la de una, DSGN-221)', not Fallo(R1) and
    (J1['set'].Txt = 'Uno.Hint') and not Fallo(R2) and Es(R2, SN_DESIGNER_SET_ITEMS_FMT) and
    Crudo(F_2).Contains('Hint = ''g2'''), Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
end;

initialization
  Apunta('set_juntas_135', '1.35: una tanda de set juzgada en UNA carga, si da lo mismo', TSetJuntas135);

end.
