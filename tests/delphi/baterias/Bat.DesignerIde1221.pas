unit Bat.DesignerIde1221;

{ delphi_designer insert y set escriben las propiedades como las guarda el
  escritor del IDE (1.22.1; David: "el juez da tambien el orden").

  Medido el 22-oct-2026 con el renderizador en --writeback (el TWriter del IDE):
  insert en VCL no escribia Width/Height (el IDE guarda el tamano del
  constructor), set ponia la propiedad nueva ARRIBA del bloque (el IDE la escribe
  en el orden de su RTTI), un Size.Width en FMX salia sin el Size.Height y el
  Size.PlatformDefault = False que anade el IDE, un Font.Style sin las Font.* ni
  el ParentFont = False, y un valor que ya da la clase se escribia (el IDE no lo
  guarda).

    I1 insert VCL TButton: Width y Height en el bloque, en el orden del IDE
    I2 ...y layout no lo da por sin tamano (sizeNotWritten)
    S1 set Hint de un boton con OnClick: Hint en su sitio (tras Height, antes de
       Caption) y el OnClick se queda, tras TabOrder
    S2 set Visible=True (el valor de la clase): DSGN-165 en notStored, sin linea
    S3 set Font.Style de un TMemo: las Font.* y ParentFont = False, como el IDE
    S4 FMX set Size.Width: Size.Height y Size.PlatformDefault = False
    S5 set Left de un TStatusBar (Align = alBottom): se escribe el que guarda el
       IDE, el que da su alineacion, y la respuesta lo dice (storedAs, DSGN-166;
       decia el valor dado mientras el fichero llevaria otro)
    G1 guarda: una referencia a un componente de otro modulo (FocusControl =
       Otro.Edit1) no se pierde al poner otra propiedad del mismo componente
    G2 guarda: set en la raiz (Color del form) como siempre, sin ideNote
    G3 guarda: insert FMX = lo que guarda el IDE (sin Size), sin ideNote
    S6 FMX set Width (stored False en su clase: su valor va en Size): ni notStored ni
       linea 0 - storedIn con el Size.Width que escribe el IDE, DSGN-167, y su linea
       (completo de Opus de la 1.22.1: decia DSGN-165, "el valor de la clase", con
       Size.Width = 120 escrito)

  De tests\python\test_designer_ide_1221.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDesignerIde1221 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Props(const Fichero: string; const Nombre: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerIde1221.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerIde1221.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ Las propiedades del nivel propio del bloque de nombre, en el orden del fichero. }
function TDesignerIde1221.Props(const Fichero: string; const Nombre: string): TArray<string>;
begin
  var Dentro := False;
  var Sangria := 0;
  var Res: TArray<string> := nil;
  for var L in Lineas(TalCual(Fichero)) do
  begin
    var T := L.Trim;
    if not Dentro then
    begin
      if T.StartsWith('object ' + Nombre + ':') then
      begin
        Dentro := True;
        Sangria := Length(L) - Length(L.TrimLeft) + 2;
      end;
      Continue;
    end;
    if (T.StartsWith('object ') or T.StartsWith('inherited ') or T.StartsWith('inline ')) or (T = 'end') then
      Break;
    if (Length(L) - Length(L.TrimLeft) = Sangria) and T.Contains(' = ') then
      Res := Res + [T.Split([' = '])[0]];
  end;
  Result := Res;
end;

procedure TDesignerIde1221.Mide;
begin
  var VCL := Jaula + '\vcl';
  var FMX := Jaula + '\fmx';
  for var C in [VCL, FMX] do
    CreaCarpeta(C);
  Arranca([], 300);
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ide', 'dir', VCL]);
  var DFM := VCL + '\UMain.dfm';
  var PAS := VCL + '\UMain.pas';
  var R := D(['command', 'insert', 'path', DFM, 'classname', 'TButton', 'component', 'BtnUno']);
  var P := Props(DFM, 'BtnUno');
  Check('I1 insert VCL TButton: Width y Height del constructor, en el orden del IDE', not Fallo(R) and
    Iguales(P, ['Left', 'Top', 'Width', 'Height', 'Caption', 'TabOrder']) and TalCual(DFM).Contains('Width = 75') and
    TalCual(DFM).Contains('Height = 25') and not TJson.De(R).Trae('ideNote'), Dice([Junta(P), Copy(R, 1, 400)]));
  R := D(['command', 'layout', 'path', DFM]);
  // (revisor de baterias de la 1.27) `not in str(.get(...))` pasaba con {} o con un error: la lista sizeNotWritten tiene que
  // ESTAR (layout la compone siempre) y el boton, entre las cajas que midio
  var J := TJson.De(R);
  Check('I2 ...y layout no lo da por sin tamano', not Fallo(R) and J['sizeNotWritten'].EsLista and
    not J.Debe('sizeNotWritten').Txt.Contains('BtnUno') and Alguno(J['boxes'].Lista, function(const B: TJson): Boolean
begin
  Result := B.EsObjeto and (B['name'].Txt = 'BtnUno');
end), Copy(R, 1, 400));
  Llama('delphi_edit', ['path', DFM, 'old', 'TabOrder = 0', 'new', '    TabOrder = 0'#10'    OnClick = BtnUnoClick']);
  Llama('delphi_edit', ['path', PAS, 'insert', 'metodo', 'inclass', 'TFormMain', 'visibility', 'published', 'code',
    'procedure BtnUnoClick(Sender: TObject);'#10'begin'#10'end;']);
  Check('fixture: el OnClick esta en el form y su metodo en la unidad', TalCual(DFM).Contains('OnClick = BtnUnoClick') and
    TalCual(PAS).Contains('BtnUnoClick'), Cola(TalCual(DFM), 300));
  R := D(['command', 'set', 'path', DFM, 'component', 'BtnUno', 'prop', 'Hint', 'value', '''Ayuda''']);
  P := Props(DFM, 'BtnUno');
  Check('S1 set Hint de un boton con OnClick: Hint en su sitio y el OnClick se queda, tras TabOrder', not Fallo(R) and
    Iguales(P, ['Left', 'Top', 'Width', 'Height', 'Hint', 'Caption', 'TabOrder', 'OnClick']) and
    TalCual(DFM).Contains('OnClick = BtnUnoClick'), Dice([Junta(P), Copy(R, 1, 400)]));
  R := D(['command', 'set', 'path', DFM, 'component', 'BtnUno', 'prop', 'Visible', 'value', 'True']);
  P := Props(DFM, 'BtnUno');
  Check('S2 set Visible=True, el valor de la clase: DSGN-165 en notStored y sin linea', not Fallo(R) and
    not MatchStr('Visible', P) and Es(TJson.De(R)['notStored'].Txt, SN_DESIGNER_IDE_NO_GUARDA_FMT),
    Dice([Junta(P), Copy(R, 1, 400)]));
  D(['command', 'insert', 'path', DFM, 'classname', 'TMemo', 'component', 'MemoUno']);
  R := D(['command', 'set', 'path', DFM, 'component', 'MemoUno', 'prop', 'Font.Style', 'value', '[fsBold]']);
  P := Props(DFM, 'MemoUno');
  Check('S3 set Font.Style de un TMemo: las Font.* y ParentFont = False, como el IDE', not Fallo(R) and
    (Menos(['Font.Charset', 'Font.Color', 'Font.Height', 'Font.Name', 'Font.Style', 'ParentFont'], Menos(P, nil)) = nil) and
    (IndexStr('Font.Style', P) < IndexStr('ParentFont', P)), Dice([Junta(P), Copy(R, 1, 400)]));
  D(['command', 'insert', 'path', DFM, 'classname', 'TLabel', 'component', 'LblUno']);
  Llama('delphi_edit', ['path', DFM, 'old', 'Caption = ''LblUno''', 'new',
    '    Caption = ''LblUno'''#10'    FocusControl = Otro.Edit1']);
  Check('fixture: la etiqueta con una referencia a otro modulo', TalCual(DFM).Contains('FocusControl = Otro.Edit1'),
    Cola(TalCual(DFM), 400));
  R := D(['command', 'set', 'path', DFM, 'component', 'LblUno', 'prop', 'Hint', 'value', '''Pista''']);
  Check('G1 guarda: la referencia a otro modulo no se pierde al poner otra propiedad', not Fallo(R) and
    TalCual(DFM).Contains('FocusControl = Otro.Edit1') and not (TJson.De(R)['notStored'].Txt).Contains('FocusControl'),
    Dice([Junta(Props(DFM, 'LblUno')), Copy(R, 1, 400)]));
  D(['command', 'insert', 'path', DFM, 'classname', 'TStatusBar', 'component', 'SbUno']);
  R := D(['command', 'set', 'path', DFM, 'component', 'SbUno', 'prop', 'Left', 'value', '20']);
  J := TJson.De(R);
  Check('S5 set Left de un TStatusBar alineado: el del IDE (0) escrito, y storedAs con DSGN-166', not Fallo(R) and
    (J['storedAs'].Txt = '0') and Es(J['storedNote'].Txt, SN_DESIGNER_IDE_GUARDA_OTRO_FMT) and
    not TalCual(DFM).Contains('    Left = 20'#13#10), Dice([Junta(Props(DFM, 'SbUno')), Copy(R, 1, 400)]));
  // V103 de la 1.23.1: la nota remite a storedAs/value, que van tal cual; el valor repetido dentro de la frase lo estropeaba
  // el enmascarador (Contraseña: salia Contrasesrv0:)
  var Nota := J['storedNote'];
  Check('S5c la nota remite a storedAs y no repite los valores (V103)', Nota.Trae('storedAs') and not Nota.Trae('not 20'),
    Nota.Txt);
  // (el 20 lo guarda el IDE como ExplicitLeft, lo de antes de alinear: su DefineProperties, detras de las publicadas)
  Check('S5 ...y el 20 queda como ExplicitLeft, detras de las publicadas, como el IDE',
    TalCual(DFM).Contains('    ExplicitLeft = 20'#13#10) and (Props(DFM, 'SbUno')[High(Props(DFM, 'SbUno'))] = 'ExplicitLeft'),
    Junta(Props(DFM, 'SbUno')));
  R := D(['command', 'set', 'path', DFM, 'component', 'FormMain', 'prop', 'Color', 'value', 'clRed']);
  Check('G2 guarda: set en la raiz como siempre, sin ideNote', not Fallo(R) and TalCual(DFM).Contains('Color = clRed') and
    not TJson.De(R).Trae('ideNote'), Copy(R, 1, 300));
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Fm', 'dir', FMX]);
  var Fmxf := Ficheros(FMX, '*.fmx')[0];
  R := D(['command', 'insert', 'path', Fmxf, 'classname', 'TButton', 'component', 'BtnF']);
  P := Props(Fmxf, 'BtnF');
  Check('G3 guarda: insert FMX como lo guarda el IDE, sin Size y sin ideNote', not Fallo(R) and (P <> nil) and
    not Alguno(P, function(const XLeido: string): Boolean
begin
  Result := XLeido.StartsWith('Size.');
end) and not TJson.De(R).Trae('ideNote'), Dice([Junta(P), Copy(R, 1, 400)]));
  R := D(['command', 'set', 'path', Fmxf, 'component', 'BtnF', 'prop', 'Size.Width', 'value', '100']);
  P := Props(Fmxf, 'BtnF');
  Check('S4 FMX set Size.Width: Size.Height y Size.PlatformDefault = False, como el IDE', not Fallo(R) and
    (Menos(['Size.Width', 'Size.Height', 'Size.PlatformDefault'], Menos(P, nil)) = nil) and
    TalCual(Fmxf).Contains('Size.PlatformDefault = False'), Dice([Junta(P), Copy(R, 1, 400)]));
  R := D(['command', 'set', 'path', Fmxf, 'component', 'BtnF', 'prop', 'Width', 'value', '120']);
  J := TJson.De(R);
  Check('S6 FMX set Width (stored False): ni notStored ni linea 0, storedIn con Size.Width = 120 y DSGN-167', not Fallo(R) and
    not J.Trae('notStored') and J['storedIn'].Txt.Contains('Size.Width = 120') and
    Es(R, SN_DESIGNER_IDE_GUARDA_EN_OTRAS_FMT) and (J['line'].Num > 0), Copy(R, 1, 500));
  Nota := J['storedNote'];
  Check('S6c ...y storedNote remite a storedIn sin repetir lo que escribe el IDE (V103)', Nota.Trae('storedIn') and
    not Nota.Trae('Size.Width'), Nota.Txt);
  Check('S6 ...y el fichero lleva el Size.Width que guarda el IDE',
    TalCual(Fmxf).Contains('Size.Width = 120.000000000000000000'), Cola(TalCual(Fmxf), 400));
end;

initialization
  Apunta('designer_ide_1221', 'designer como lo guarda el IDE 1.22.1', TDesignerIde1221);

end.
