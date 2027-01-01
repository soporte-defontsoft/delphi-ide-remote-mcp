unit Bat.SetItems132;

{ 1.32.0 (P2 del cierre): delphi_designer set con items - varios componentes en UNA escritura, todo o nada.

  Medido en un informe de campo (3-dic-2026): unas 50 llamadas para colocar un tiquet, un set por componente. set
  toma ahora items: una lista de (component, prop, value) o (component, props), cada uno juzgado como un set suelto
  (PoneEnMemoria, el de set de una y de props) sobre lo que deja el anterior; una negativa de cualquiera y no se
  escribe ninguno.

    S1 dos componentes en una llamada: los dos escritos, el vecino alClient realineado por el segundo, la respuesta
       con set=[...], items y DSGN-221 (ROJO contra la 1.31: items no va con set)
    S2 todo o nada: la segunda entrada no vale y el fichero sigue como estaba, byte a byte (DSGN-196, entrada 2)
    S3 items con un component suelto: DSGN-219
    S4 entradas sin su forma: sin component, con prop y props a la vez, un Name: DSGN-220, sin escribir nada
    S5 una entrada que no cambia nada y otra que si: se escribe la segunda; la primera lo dice (nota, o previous = value)
    S6 (guarda, regla 7) set de una propiedad y set con props siguen como antes (sus respuestas, su escritura)

  De tests\python\test_set_items_132.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSetItems132 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Bloque(const Fichero: string; const Nombre: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TSetItems132.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TSetItems132.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

function TSetItems132.Bloque(const Fichero: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := Lineas(TalCual(Fichero));
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    if L.Trim.StartsWith('object ' + Nombre + ':') then
    begin
      var Sangria_ := Length(L) - Length(L.TrimLeft);
      var Res: TArray<string> := [L.Trim];
      for var M in Copy(LasLineas, I + 1, MaxInt) do
      begin
        Res := Res + [M.Trim];
        if (M.Trim = 'end') and (Length(M) - Length(M.TrimLeft) = Sangria_) then
          Break;
      end;
      Exit(Res);
    end;
  end;
  Result := nil;
end;

procedure TSetItems132.Mide;
begin
  var VCL := Jaula + '\vcl';
  CreaCarpeta(VCL);
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Si', 'dir', VCL]);
  var F := Ficheros(VCL, '*.dfm')[0];
  var R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Cabecera', 'props', 'Align=alTop;Height=41']),
    Obj(['classname', 'TMemo', 'component', 'Cuerpo', 'props', 'Align=alClient']),
    Obj(['classname', 'TButton', 'component', 'Boton', 'parent', 'Cabecera'])])]);
  Check('fixture: un alTop con un boton dentro y un alClient', not Fallo(R) and (Bloque(F, 'Boton') <> nil), Copy(R, 1, 300));
  // S1
  R := D(['command', 'set', 'path', F, 'items', Lista([Obj(['component', 'Boton', 'prop', 'Caption', 'value', '''Aceptar''']),
    Obj(['component', 'Cabecera', 'props', 'Height=80;Caption=Cab'])])]);
  var J := TJson.De(R);
  var Items := J['items'];
  var Otros := J['othersWritten']; // de la lista entera: el Caption no mueve nada y van juntas (V32 de la 1.41)
  Check('S1 set items de dos componentes: los dos escritos en una llamada, el vecino alClient realineado por el segundo ' +
      'y la respuesta con set, items y DSGN-277 (ROJO contra la 1.31: items no va con set)', not Fallo(R) and
    MatchStr('Caption = ''Aceptar''', Bloque(F, 'Boton')) and MatchStr('Height = 80', Bloque(F, 'Cabecera')) and
    MatchStr('Caption = ''Cab''', Bloque(F, 'Cabecera')) and MatchStr('Top = 80', Bloque(F, 'Cuerpo')) and
    Iguales(J['set'].Textos, ['Boton', 'Cabecera']) and (Length(Items.Lista) = 2) and
    Alguno(Otros.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Cuerpo: Top = 80');
end) and Es(R, SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT), Dice([Copy(R, 1, 600), Junta(Bloque(F, 'Cuerpo'))]));
  // S2
  var Antes := Crudo(F);
  R := D(['command', 'set', 'path', F, 'items', Lista([Obj(['component', 'Boton', 'prop', 'Caption', 'value', '''Otro''']),
    Obj(['component', 'Cabecera', 'prop', 'Height', 'value', 'alto'])])]);
  Check('S2 todo o nada: la segunda entrada no vale y el form sigue como estaba, byte a byte (DSGN-196, entrada 2)',
    Fallo(R) and Es(R, SR_DESIGNER_ITEMS_ENTRADA_FMT) and R.Contains('entry 2 of 2') and (Crudo(F) = Antes), Copy(R, 1, 400));
  // S3
  R := D(['command', 'set', 'path', F, 'component', 'Boton', 'items',
    Lista([Obj(['component', 'Boton', 'prop', 'Caption', 'value', '''X'''])])]);
  Check('S3 items con un component suelto: DSGN-219 y nada escrito', Abre(R, SR_DESIGNER_SET_ITEMS_Y_SUELTO) and
    (Crudo(F) = Antes), Copy(R, 1, 300));
  // S4
  var Malas := Dic(['sin component', Lista([Obj(['prop', 'Caption', 'value', '''X'''])]), 'prop y props',
    Lista([Obj(['component', 'Boton', 'prop', 'Caption', 'value', '''X''', 'props', 'Width=90'])]), 'un Name',
    Lista([Obj(['component', 'Boton', 'prop', 'Name', 'value', 'Otro'])])]);
  var Respuestas := DicDe(Malas.Textos, function(K: string): string
begin
  Result := D(['command', 'set', 'path', F, 'items', Malas.Debe(K).Copia]);
end);
  Check('S4 entradas sin su forma (sin component, prop y props a la vez, un renombre): DSGN-220 y nada escrito',
    Todos(Respuestas.Valores, function(const V: TJson): Boolean
begin
  Result := Abre(V.Txt, SR_DESIGNER_SET_ITEMS_ENTRADA_FMT);
end) and (Crudo(F) = Antes), DicDe(Respuestas.Textos, function(K: string): string
begin
  Result := Copy(Respuestas.Debe(K).Txt, 1, 160);
end).Txt);
  // S5
  R := D(['command', 'set', 'path', F, 'items', Lista([Obj(['component', 'Boton', 'prop', 'Caption', 'value', '''Aceptar''']),
    Obj(['component', 'Boton', 'prop', 'Width', 'value', '90'])])]);
  J := TJson.De(R);
  // (desde la 1.38 las entradas del MISMO componente se juzgan y se contestan juntas: una por componente)
  var Props := PorClave(J.Hondo(['items', 'props']), 'prop');
  Check('S5 una entrada que no cambia nada y otra que si, del mismo: se escribe la segunda, y la primera dice que ya ' +
      'estaba (previous = value)', not Fallo(R) and MatchStr('Width = 90', Bloque(F, 'Boton')) and
    (Length(J['items'].Lista) = 1) and (Props['Caption']['previous'].Txt = Props['Caption']['value'].Txt) and
    (Props['Caption']['value'].Txt = '''Aceptar''') and (Props['Width']['previous'].Txt = '75'), Copy(R, 1, 500));
  R := D(['command', 'set', 'path', F, 'items', Lista([Obj(['component', 'Boton', 'prop', 'Caption', 'value', '''Aceptar''']),
    Obj(['component', 'Cabecera', 'prop', 'Caption', 'value', '''Cab2'''])])]);
  Items := TJson.De(R)['items'];
  Check('S5 ...de dos componentes: cada uno el suyo, y el que no cambia lo dice con su nota', (Length(Items.Lista) = 2) and
    Es(Items.Debe('[0]')['note'].Txt, SN_DESIGNER_NADA_CAMBIA_FMT) and MatchStr('Caption = ''Cab2''', Bloque(F, 'Cabecera')),
    Copy(R, 1, 500));
  // S6 (guarda, regla 7): los dos sets de siempre
  var R1 := D(['command', 'set', 'path', F, 'component', 'Boton', 'prop', 'Hint', 'value', '''h''']);
  var R2 := D(['command', 'set', 'path', F, 'component', 'Boton', 'props', 'Left=12;Top=9']);
  var J1 := TJson.De(R1);
  var J2 := TJson.De(R2);
  Check('S6 (guarda) set de una propiedad y set con props, como antes: sus respuestas y su escritura', not Fallo(R1) and
    (J1['set'].Txt = 'Boton.Hint') and (J1['line'].Num(0) > 0) and MatchStr('Hint = ''h''', Bloque(F, 'Boton')) and
    not Fallo(R2) and (J2['set'].Txt = 'Boton') and (Length(J2['props'].Lista) = 2) and
    MatchStr('Left = 12', Bloque(F, 'Boton')) and MatchStr('Top = 9', Bloque(F, 'Boton')),
    Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
end;

initialization
  Apunta('set_items_132', '1.32.0: set con items, varios componentes en una escritura', TSetItems132);

end.
