unit Bat.ColorSinAlfaForm1231;

{ Un color de menos de 8 cifras en un .fmx (V154 de la 1.23.1).

  delphi_edit escribia Fill.Color = xFF7DFC6 sin decir nada y delphi_designer lint decia CLEAN
  (medido en vivo el 28-oct): FMX lo carga x0FF7DFC6, alfa 0F, casi transparente. El mismo fallo
  que V152 en los .style, que llego de un tema real. designer set/insert ya escriben como el IDE
  (storedAs). Cuantas cifras: gramatica propia (Lsp.Styles.EsColorSinAlfa); como lo carga FMX: el
  escritor del IDE (Lsp.FormRender.ComoLoEscribeElIde, el ayudante, fuera del cerrojo). Rojas
  contra 417ee2c:

    C1 lint de un form con Fill.Color = xFF7DFC6: no CLEAN, DSGN-176 nombra Rect1.Fill.Color, su
       linea y lo que guarda el IDE (x0FF7DFC6)
    C2 delphi_edit que escribe ese color: su respuesta lleva DSGN-176
    C3 delphi_edit de otra linea (el color ya estaba): sin DSGN-176 (solo lo que la edicion trae,
       como DSGN-175 desde V143)
    C4 un changeset que escribe xF7DFC6: su respuesta lleva DSGN-176 (x00F7DFC6)
    C5 (control) un color de 8 cifras escrito con delphi_edit: sin DSGN-176, y el lint CLEAN

  De tests\python\test_color_sin_alfa_form_1231.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NOTA = SN_DESIGNER_COLORES_SIN_ALFA_FMT;

type
  TColorSinAlfaForm1231 = class(TPrueba)
  strict private
    Ancla: string;
    Original: string;
    Fmx: string;
    function Lint(const Fmx: string): string;
    function Limpio(const R: string): Boolean;
    procedure Guarda(const ElTexto: string);
    function ConColor(const Valor: string): string;
    function LineaDe(const ElTexto: string; const Trozo: string): Integer;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TColorSinAlfaForm1231.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TColorSinAlfaForm1231.Lint(const Fmx: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'lint', 'path', Fmx], 300);
end;

function TColorSinAlfaForm1231.Limpio(const R: string): Boolean;
begin
  Result := Abre(R, SN_DESIGNER_LINT_OK_FMT);
end;

procedure TColorSinAlfaForm1231.Guarda(const ElTexto: string);
begin
  EscribeCrudo(Fmx, #$EF#$BB#$BF + AUtf8(ElTexto));
end;

function TColorSinAlfaForm1231.ConColor(const Valor: string): string;
begin
  Result := Original.Replace(Ancla, Format('    Size.PlatformDefault = False'#13#10'    Fill.Color = %s'#13#10'  end'#13#10,
    [Valor]));
end;

function TColorSinAlfaForm1231.LineaDe(const ElTexto: string; const Trozo: string): Integer;
begin
  Result := IndexStr(Trozo, ElTexto.Split([#13#10])) + 1;
end;

procedure TColorSinAlfaForm1231.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var Dir := Base + '\App';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', Dir]);
  Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Fmx := Dir + '\UMain.fmx';
  R := Llama('delphi_designer', ['command', 'insert', 'path', Fmx, 'classname', 'TRectangle', 'component', 'Rect1'], 300);
  Check('fixture: Rect1 insertado', R.Replace(' ', '').Contains('"inserted":"Rect1"'), Copy(R, 1, 300));
  Original := TalCual(Fmx);
  Ancla := '    Size.PlatformDefault = False'#13#10'  end'#13#10;
  Exige(Veces(Ancla, Original) = 1, Original);
  Guarda(ConColor('xFF7DFC6'));
  R := Lint(Fmx);
  var Linea := LineaDe(ConColor('xFF7DFC6'), '    Fill.Color = xFF7DFC6');
  Check('C1 lint: no CLEAN y DSGN-176 nombra Rect1.Fill.Color, su linea y lo que guarda el IDE', not Limpio(R) and
    Es(R, NOTA) and R.Contains('Rect1.Fill.Color' +
    TrozoDeFormato(SF_DESIGNER_COLOR_SIN_ALFA_FMT, 2, ['xFF7DFC6', IntToStr(Linea)])) and R.Contains('x0FF7DFC6'),
    Copy(R, 1, 900));
  Guarda(Original);
  R := Llama('delphi_edit', ['path', Fmx, 'old', '    Size.PlatformDefault = False'#10'  end', 'new',
    '    Size.PlatformDefault = False'#10'    Fill.Color = xFF7DFC6'#10'  end'], 300);
  Check('C2 delphi_edit que escribe un color de 7 cifras: su respuesta lleva DSGN-176',
    TextoUtf8(Fmx).Contains('Fill.Color = xFF7DFC6') and Es(R, NOTA) and R.Contains('x0FF7DFC6'), Cola(R, 900));
  R := Llama('delphi_edit', ['path', Fmx, 'old', '    Position.X = 10.000000000000000000', 'new',
    '    Position.X = 20.000000000000000000'], 300);
  // que la edicion se hizo: delphi_edit contesta texto, como_json daba {} y 'error' not in {} pasaba con cualquier respuesta
  // (revisor de baterias de la 1.27)
  Check('C3 delphi_edit de otra linea (el color ya estaba): sin DSGN-176', not Fallo(R) and
    TextoUtf8(Fmx).Contains('Position.X = 20.000000000000000000') and not Es(R, NOTA), Cola(R, 700));
  Guarda(ConColor('xFFF7DFC6'));
  var I := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', I, 'kind', 'edit', 'path', Fmx, 'old', '    Fill.Color = xFFF7DFC6',
    'new', '    Fill.Color = xF7DFC6']);
  Llama('delphi_changeset', ['command', 'preview', 'id', I], 300);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', I], 300);
  Check('C4 un changeset que escribe xF7DFC6: su respuesta lleva DSGN-176 (x00F7DFC6)', Es(R, NOTA) and
    R.Contains('x00F7DFC6'), Cola(R, 900));
  Guarda(Original);
  R := Llama('delphi_edit', ['path', Fmx, 'old', '    Size.PlatformDefault = False'#10'  end', 'new',
    '    Size.PlatformDefault = False'#10'    Fill.Color = xFFF7DFC6'#10'  end'], 300);
  // ...y que se escribio: "sin DSGN-176" pasaba tambien con la edicion negada (revisor de baterias de la 1.27)
  Check('C5 (control) un color de 8 cifras: se escribe, sin DSGN-176', not Fallo(R) and
    TextoUtf8(Fmx).Contains('Fill.Color = xFFF7DFC6') and not Es(R, NOTA), Cola(R, 700));
  R := Lint(Fmx);
  Check('C5 ...y el lint CLEAN', Limpio(R), Copy(R, 1, 600));
end;

initialization
  Apunta('color_sin_alfa_form_1231', 'color sin alfa en un form 1.23.1 (V154)', TColorSinAlfaForm1231);

end.
