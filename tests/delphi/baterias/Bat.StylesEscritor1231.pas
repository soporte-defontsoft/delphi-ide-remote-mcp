unit Bat.StylesEscritor1231;

{ delphi_styles set pregunta al escritor de FMX, como designer set (V141 de la 1.23.1).

  set escribia el valor que le daban, tal cual, y una propiedad nueva justo detras de StyleName.
  Un color de 6 cifras (xF7DFC6) salia CHANGED y FMX lo carga x00F7DFC6: alfa 00, invisible;
  designer set del mismo valor decia storedAs (medido el 28-oct, report de fable-opencode). El juez:
  el escritor de FMX tal como lo usa el IDE, el conversor de 32 bits (totext): el de 64 escribe los
  flotantes con 17 decimales y el IDE con 18 (medido con los .style de los Samples).

    S1 Fill.Color = xF7DFC6: se escribe x00F7DFC6 y lo dice STYLE-058 (ROJA contra b28336a: tal cual)
    S2 una propiedad NUEVA (Opacity) va donde la pone el escritor: detras de HitTest, no detras de
       StyleName (ROJA)
    S3 el valor que ya da la clase (Opacity = 1) en un objeto que tenia 0.5: la linea se quita y lo
       dice STYLE-059 (ROJA: escribia Opacity = 1)
    S4 un flotante con sus 18 decimales: sin STYLE-058 (el escritor de 32 bits lo escribe igual; con
       el de 64 saldria 0.25000000000000000)
    S5 (control) un color de 8 cifras: sin STYLE-058
    S6 0.4 en una propiedad Single (Opacity): el escritor guarda 0.400000005960464500, el valor que
       FMX carga, y STYLE-058 lo dice (medido: el IDE escribe igual un Single)

  V152: delphi_styles lint no veia un color de menos de 8 cifras. xFF7DFC6 por xFFF7DFC6 en un tema
  real (el editrostyle de un proyecto): FMX lo carga x0FF7DFC6, alfa 0F, casi transparente, y solo la
  vista previa lo enseno (informe de fable-opencode, 28-oct). Cuantas cifras: gramatica propia; como lo
  carga FMX: su escritor. Medido antes: en tres temas reales el escritor reescribe ~190 propiedades por
  fichero (defectos, colores con nombre, TabOrder, orden de un set), todo benigno: no se dice todo lo
  que reescribe, solo esto. Rojas contra 42f24cd:
    S7 lint de un .style con xFF7DFC6 y x000000: colorsWithoutAlpha los dice con su linea y como los
       carga FMX (x0FF7DFC6), STYLE-061, y clean es false
    S8 (control) el mismo fichero con 8 cifras y un color con nombre: sin colorsWithoutAlpha
    S9 (control de V141) set de xFF7DFC6: se escribe x0FF7DFC6 y STYLE-058 lo dice

  V173h y V173i (29-oct, revisor del disenador #8 y #9), rojas contra 6334404:
    S10 (V173h) lint de un .style con Fill.Color = $F7DFC6 (6 cifras con $, como lo escribe Pascal):
        colorsWithoutAlpha lo dice; la gramatica solo veia x
    S11 (V173i) set de xfff7dfc5 (8 cifras, minusculas): el escritor lo guarda xFFF7DFC5 y STYLE-058
        lo dice SIN la pista de "menos de 8 cifras" (se miraba si lo guardado empezaba por x)
    S12 (control) set de xF7DFC6: STYLE-058 CON la pista
    S13 (V173g) lint de un degradado con un item Color = xFF5FBF5: colorsWithoutAlpha lo dice, con
        la clave de su item (Fill.Gradient.Points[0].Color) y como lo carga FMX (x0FF5FBF5); los
        candidatos eran solo las propiedades del nivel propio, fuera de las colecciones
    S14 (control) el otro item, con sus 8 cifras (xFFFFFFFF): no sale
    S15 (V173d) set child=Fondo (un objeto con NOMBRE, sin StyleName) de xF7DFC6: se escribe
        x00F7DFC6 y lo dice STYLE-058. El juicio buscaba el objeto por su nombre en lo que
        devuelve el escritor, que quita los nombres: STYLE-060 "sin escritor" y xF7DFC6 tal cual
    S16 (V173b) set Width = 100 (stored False en FMX: el escritor la guarda en Size.Width): se
        escribe Size.Width = 100, no queda una linea Width, y lo dice STYLE-062. Decia STYLE-059 "el
        valor de la clase" y quitaba la linea: ni 50 ni 100. El juez, el escritor: lo que escribe del
        objeto antes y despues del cambio; y la que se pone, la ultima al juzgar (medido: Width = 100
        DELANTE de Size.Width = 50 carga 50, detras carga 100)
    S17 (control) el mismo set con Align = Client: el tamano lo pone la alineacion y el escritor
        guarda 50 (medido): STYLE-059 sigue siendo la respuesta ("donde la clase deja el valor")

  Completo de Hermes de la 1.27.0 (B12b de la 1.28), roja contra d99170d:
    S20 Width = 120 cuando el fichero YA tiene Size.Width = 120 (sin Align): el escritor deja el
        objeto como lo deja el fichero. STYLE-059 decia "el valor que ya da su clase", y el 120 era
        del FICHERO; ahora dice las dos razones (la clase, u otras propiedades del fichero) y que no
        se escribio nada, y el fichero queda intacto. Los dos casos dan el mismo objeto escrito: el
        texto dice lo que el juez mide, sin lista de nombres que los separe

  De tests\python\test_styles_escritor_1231.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  ORIGINAL = 'object TStyleContainer'#13#10'  object TRectangle'#13#10'    StyleName = ''cardstyle'''#13#10'    Align = ' +
      'Client'#13#10'    Fill.Color = xFFFFFFFF'#13#10'    HitTest = False'#13#10'    Size.Width = ' +
      '50.000000000000000000'#13#10'    Size.Height = 50.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'  end'#13#10'end'#13#10;

type
  TStylesEscritor1231 = class(TPrueba)
  strict private
    ST: string;
    Style: string;
    procedure Guarda(const ElTexto: string = ORIGINAL);
    function LeeUno: string;
    function Pon_(const Prop: string; const Valor: string): string;
    procedure Lint(out ASale1: string; out ASale2: TJson);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TStylesEscritor1231.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

procedure TStylesEscritor1231.Guarda(const ElTexto: string = ORIGINAL);
begin
  Escribe(Style, ElTexto, Ansi);
end;

function TStylesEscritor1231.LeeUno: string;
begin
  Exit(DeAnsi(Crudo(Style)));
end;

function TStylesEscritor1231.Pon_(const Prop: string; const Valor: string): string;
begin
  Result := Llama('delphi_styles', ['command', 'set', 'path', Style, 'style', 'cardstyle', 'prop', Prop, 'value', Valor]);
end;

procedure TStylesEscritor1231.Lint(out ASale1: string; out ASale2: TJson);
begin
  var R := Llama('delphi_styles', ['command', 'lint', 'path', ST], 180);
  ASale1 := R;
  ASale2 := TJson.De(R);
end;

procedure TStylesEscritor1231.Mide;
begin
  ST := Base + '\Styles';
  CreaCarpeta(ST);
  Style := ST + '\Uno.style';
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  Guarda;
  var R := Pon_('Fill.Color', 'xF7DFC6');
  Check('S1 un color de 6 cifras se escribe como FMX lo guarda (x00F7DFC6) y STYLE-058 lo dice',
    LeeUno.Contains('Fill.Color = x00F7DFC6') and Es(R, SN_STYLES_GUARDADA_COMO_FMT), Dice([Copy(R, 1, 400), LeeUno]));
  Guarda;
  R := Pon_('Opacity', '0.500000000000000000');
  var LasLineas := Cada(LeeUno.Split([#13#10]), function(X: string): string
begin
  Result := X.Trim;
end);
  Check('S2 una propiedad nueva va donde la pone el escritor: detras de HitTest',
    MatchStr('Opacity = 0.500000000000000000', LasLineas) and
    (IndexStr('Opacity = 0.500000000000000000', LasLineas) = IndexStr('HitTest = False', LasLineas) + 1),
    Dice([Copy(R, 1, 300), Junta(LasLineas)]));
  Guarda(ORIGINAL.Replace('    HitTest = False'#13#10, '    HitTest = False'#13#10'    Opacity = 0.500000000000000000'#13#10));
  R := Pon_('Opacity', '1');
  Check('S3 el valor que ya da la clase: la linea se quita y STYLE-059 lo dice', not LeeUno.Contains('Opacity') and
    Es(R, SN_STYLES_NO_GUARDADA_FMT), Dice([Copy(R, 1, 400), LeeUno]));
  Guarda;
  R := Pon_('Opacity', '0.250000000000000000');
  Check('S4 un flotante con sus 18 decimales: sin STYLE-058 (el escritor de 32 bits, el del IDE)',
    LeeUno.Contains('Opacity = 0.250000000000000000') and not Es(R, SN_STYLES_GUARDADA_COMO_FMT),
    Dice([Copy(R, 1, 400), LeeUno]));
  Guarda;
  R := Pon_('Opacity', '0.400000000000000000');
  Check('S6 0.4 en un Single: se guarda 0.400000005960464500, como el IDE, y STYLE-058 lo dice',
    LeeUno.Contains('Opacity = 0.400000005960464500') and Es(R, SN_STYLES_GUARDADA_COMO_FMT), Dice([Copy(R, 1, 400), LeeUno]));
  Guarda;
  R := Pon_('Fill.Color', 'xFF102030');
  Check('S5 (control) un color de 8 cifras: sin STYLE-058', LeeUno.Contains('Fill.Color = xFF102030') and
    not Es(R, SN_STYLES_GUARDADA_COMO_FMT), Dice([Copy(R, 1, 400), LeeUno]));
  // V152: el lint y los colores de menos de 8 cifras
  var SINAlfa := ORIGINAL.Replace('    Fill.Color = xFFFFFFFF'#13#10,
    '    Fill.Color = xFF7DFC6'#13#10'    Stroke.Color = x000000'#13#10);
  Guarda(SINAlfa);
  var J: TJson;
  Lint(R, J);
  var Colores := J['colorsWithoutAlpha'];
  var Linea7 := IndexStr('    Fill.Color = xFF7DFC6', SINAlfa.Split([#13#10])) + 1;
  var C7 := LosQue(Colores.Lista, function(const C: TJson): Boolean
begin
  Result := (C['value'].Txt = 'xFF7DFC6');
end);
  var C6 := LosQue(Colores.Lista, function(const C: TJson): Boolean
begin
  Result := (C['value'].Txt = 'x000000');
end);
  Check('S7 lint: el color de 7 cifras sale, con su linea, su estilo y como lo carga FMX (x0FF7DFC6)', (Length(C7) = 1) and
    (C7[0]['line'].Num = Linea7) and (C7[0]['prop'].Txt = 'Fill.Color') and (C7[0]['style'].Txt = 'cardstyle') and
    (C7[0]['loadedAs'].Txt = 'x0FF7DFC6'), Copy(R, 1, 900));
  Check('S7 ...y el de 6 cifras, con lo que guarda el escritor (no x000000)', (Length(C6) = 1) and
    not MatchStr(C6[0]['loadedAs'].Txt, ['x000000', '']), Copy(R, 1, 900));
  Check('S7 ...con su nota STYLE-061, y clean es false', Es(R, SN_STYLES_COLORES_SIN_ALFA_FMT) and J['clean'].No,
    Copy(R, 1, 900));
  Guarda(ORIGINAL.Replace('    Fill.Color = xFFFFFFFF'#13#10,
    '    Fill.Color = xFFF7DFC6'#13#10'    Stroke.Color = claBlack'#13#10));
  Lint(R, J);
  // sobre un lint que CONTESTO y salio limpio (clean, la clave que S7 lee false): con j={} pasaba tambien (revisor de baterias
  // de la 1.27)
  Check('S8 (control) 8 cifras y un color con nombre: sin colorsWithoutAlpha', J['clean'].Si and
    not J.Trae('colorsWithoutAlpha') and not Es(R, SN_STYLES_COLORES_SIN_ALFA_FMT), Copy(R, 1, 600));
  Guarda;
  R := Pon_('Fill.Color', 'xFF7DFC6');
  Check('S9 (V141) set de un color de 7 cifras: se escribe x0FF7DFC6 y STYLE-058 lo dice',
    LeeUno.Contains('Fill.Color = x0FF7DFC6') and Es(R, SN_STYLES_GUARDADA_COMO_FMT), Dice([Copy(R, 1, 400), LeeUno]));
  // V173h: un color sin alfa escrito con $
  Guarda(ORIGINAL.Replace('    Fill.Color = xFFFFFFFF'#13#10, '    Fill.Color = $F7DFC6'#13#10));
  Lint(R, J);
  var C10 := LosQue(J['colorsWithoutAlpha'].Lista, function(const C: TJson): Boolean
begin
  Result := (C['value'].Txt = '$F7DFC6');
end);
  Check('S10 (V173h) lint: $F7DFC6 (6 cifras con $) sale en colorsWithoutAlpha, con como lo carga FMX', (Length(C10) = 1) and
    not MatchStr(C10[0]['loadedAs'].Txt, ['$F7DFC6', '']) and Es(R, SN_STYLES_COLORES_SIN_ALFA_FMT), Copy(R, 1, 900));
  // V173i: la pista de las 8 cifras, solo si el valor dado tiene menos (un fragmento sin etiqueta: se busca por su texto del
  // catalogo)
  var Pista := SF_STYLES_COLOR_8_CIFRAS.Trim;
  Guarda;
  R := Pon_('Fill.Color', 'xfff7dfc5');
  Check('S11 (V173i) set de xfff7dfc5 (8 cifras): STYLE-058 sin la pista de menos de 8 cifras',
    LeeUno.Contains('Fill.Color = xFFF7DFC5') and Es(R, SN_STYLES_GUARDADA_COMO_FMT) and not R.Contains(Pista),
    Dice([Copy(R, 1, 500), LeeUno]));
  Guarda;
  R := Pon_('Fill.Color', 'xF7DFC6');
  Check('S12 (control) set de xF7DFC6 (6 cifras): STYLE-058 con la pista', Es(R, SN_STYLES_GUARDADA_COMO_FMT) and
    R.Contains(Pista), Copy(R, 1, 500));
  // V173g: los colores de los items de una coleccion (los puntos de un degradado)
  var Degradado := 'object TStyleContainer'#13#10'  object TRectangle'#13#10'    StyleName = ''gradstyle'''#13#10'    ' +
      'Fill.Kind = Gradient'#13#10'    Fill.Gradient.Points = <'#13#10'      item'#13#10'        Color = ' +
      'xFF5FBF5'#13#10'      end'#13#10'      item'#13#10'        Color = xFFFFFFFF'#13#10'        Offset = ' +
      '1.000000000000000000'#13#10'      end>'#13#10'  end'#13#10'end'#13#10;
  Guarda(Degradado);
  Lint(R, J);
  Colores := J['colorsWithoutAlpha'];
  var C13 := LosQue(Colores.Lista, function(const C: TJson): Boolean
begin
  Result := (C['value'].Txt = 'xFF5FBF5');
end);
  Check('S13 (V173g) lint: el Color de un item del degradado sale, con la clave de su item y como lo carga FMX',
    (Length(C13) = 1) and (C13[0]['prop'].Txt = 'Fill.Gradient.Points[0].Color') and
    (C13[0]['line'].Num = IndexStr('        Color = xFF5FBF5', Degradado.Split([#13#10])) + 1) and
    (C13[0]['loadedAs'].Txt = 'x0FF5FBF5') and (C13[0]['style'].Txt = 'gradstyle'), Copy(R, 1, 900));
  Check('S14 (control) el item con sus 8 cifras no sale', LosQue(Colores.Lista, function(const C: TJson): Boolean
begin
  Result := (C['value'].Txt = 'xFFFFFFFF');
end) = nil, Copy(R, 1, 900));
  // V173d: el objeto del escritor, por su posicion (el escritor quita los nombres)
  Guarda(ORIGINAL.Replace('    Size.PlatformDefault = False'#13#10,
    '    Size.PlatformDefault = False'#13#10'    object Fondo: TRectangle'#13#10'      Fill.Color = xFFFFFFFF'#13#10'   ' +
        ' end'#13#10));
  R := Llama('delphi_styles', ['command', 'set', 'path', Style, 'style', 'cardstyle', 'child', 'Fondo', 'prop', 'Fill.Color',
    'value', 'xF7DFC6']);
  Check('S15 (V173d) set de un hijo con nombre y sin StyleName: x00F7DFC6 y STYLE-058, no STYLE-060',
    LeeUno.Contains('Fill.Color = x00F7DFC6') and Es(R, SN_STYLES_GUARDADA_COMO_FMT) and not Es(R, SN_STYLES_SIN_ESCRITOR),
    Dice([Copy(R, 1, 500), LeeUno]));
  // V173b: una stored False (Width de FMX) va donde la guarda su escritor (Size.Width); sin Align: con Align = Client el
  // tamano lo da la alineacion (S17)
  Guarda(ORIGINAL.Replace('    Align = Client'#13#10, ''));
  R := Pon_('Width', '100');
  LasLineas := Cada(LeeUno.Split([#13#10]), function(X: string): string
begin
  Result := X.Trim;
end);
  Check('S16 (V173b) set Width = 100: Size.Width = 100 escrito, sin linea Width, y STYLE-062 (no STYLE-059)',
    MatchStr('Size.Width = 100.000000000000000000', LasLineas) and (LosQue(LasLineas, function(const X: string): Boolean
begin
  Result := X.StartsWith('Width =');
end) = nil) and Es(R, SN_STYLES_GUARDADA_EN_OTRAS_FMT) and not Es(R, SN_STYLES_NO_GUARDADA_FMT),
  Dice([Copy(R, 1, 500), LeeUno]));
  Guarda;
  R := Pon_('Width', '100');
  Check('S17 (control) con Align = Client el escritor guarda 50: STYLE-059 y Size.Width sigue en 50',
    Es(R, SN_STYLES_NO_GUARDADA_FMT) and LeeUno.Contains('Size.Width = 50.000000000000000000'),
    Dice([Copy(R, 1, 500), LeeUno]));
  // completo de Hermes de la 1.27.0: un set que deja el fichero como estaba decia STYLE-011 CHANGED y lo reescribia igual
  // (Size.Height = 30 de un hijo con Align = Contents, que el escritor guarda 26). Ni se escribe ni se copia: la fecha del
  // fichero no se mueve
  Guarda;
  var Antes := SelloDe(Style);
  R := Pon_('Size.Height', '30');
  Check('S18 lo que el escritor guarda como ya estaba (Align = Client: 50): STYLE-069 UNCHANGED, sin CHANGED, el ' +
      'fichero intacto y sin reescribir, y dice como lo guarda (50, no 30)', Es(R, SN_STYLES_SIN_CAMBIOS_FMT) and
    not Es(R, SN_STYLES_PROP_SET_FMT) and (LeeUno = ORIGINAL) and (SelloDe(Style) = Antes) and
    R.Contains('as 50.000000000000000000, not as 30'), Dice([Copy(R, 1, 500), LeeUno]));
  // (xFFFFFFFF no vale: el escritor lo guarda claWhite y eso SI cambia el fichero, medido)
  R := Pon_('HitTest', 'False');
  Check('S19 el mismo valor que ya tiene: STYLE-069 UNCHANGED, sin la frase del escritor, y el fichero sin reescribir',
    Es(R, SN_STYLES_SIN_CAMBIOS_FMT) and not R.Contains('not as') and (LeeUno = ORIGINAL) and (SelloDe(Style) = Antes),
    Dice([Copy(R, 1, 500), LeeUno]));
  // B12b: el valor que ya tiene el FICHERO en otra propiedad (Size.Width), no el de la clase
  var S20 := ORIGINAL.Replace('    Align = Client'#13#10, '').Replace('Size.Width = 50.', 'Size.Width = 120.');
  Guarda(S20);
  Antes := SelloDe(Style);
  R := Pon_('Width', '120');
  Check('S20 (B12b) Width = 120 con Size.Width = 120 ya escrito: STYLE-059 dice que no se escribio nada, y el fichero ' +
      'intacto y sin reescribir', Es(R, SN_STYLES_NO_GUARDADA_FMT) and R.Contains(SF_STYLES_NO_GUARDADA_SIN_ESCRIBIR) and
    (LeeUno = S20) and (SelloDe(Style) = Antes), Dice([Copy(R, 1, 500), LeeUno]));
end;

initialization
  Apunta('styles_escritor_1231', 'styles set, lint y el escritor de FMX 1.23.1 (V141, V152)', TStylesEscritor1231);

end.
