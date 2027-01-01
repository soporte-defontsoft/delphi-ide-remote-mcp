unit Bat.LookupSinEstilo1231;

{ Un StyleLookup que ningun estilo define (V75 de la 1.23.1): designer set lo escribia, el lint
  del disenador decia CLEAN y preview lo dibujaba con el estilo de su clase (medido el 28-oct). El
  juez ya existia en delphi_styles lint: el estilo por defecto de la plataforma
  (PlatformDefaultStyleNames). Ahora lo pregunta tambien el disenador, como NOTA (DSGN-175): FMX
  no revienta, dibuja el estilo de la clase, y un estilo que el proyecto cargue en ejecucion solo
  lo ve delphi_styles lint con su carpeta.

    L1 lint de un form con StyleLookup = 'estiloquenoexiste': NO dice CLEAN y la nota DSGN-175
       nombra el componente y el lookup (ROJA contra 464c4cc: CLEAN)
    L2 control: StyleLookup = 'buttonstyle' (del estilo por defecto): CLEAN
    L3 control: StyleLookup = '' (el estilo de su clase): CLEAN
    L4 designer set StyleLookup=otroquenoexiste: la respuesta lleva DSGN-175 (roja)
    L5 delphi_edit que escribe un StyleLookup que no existe: sus avisos llevan DSGN-175 (roja)
    L6 con un TStyleBook en el form (sus estilos van en binario y no se leen): sin DSGN-175

  V143: tras una edicion, la nota dice solo los StyleLookup que ELLA trae (iba la lista entera en
  cada edicion: 91 lineas por cambiar una Opacity, medido el 28-oct). Rojas contra b2b7024:
    L7 designer set de otra propiedad del mismo componente: sin DSGN-175
    L8 delphi_edit de una linea sin StyleLookup: sin DSGN-175
    L9 ...la tanda (edits): sin DSGN-175
    L10 ...un changeset: sin DSGN-175; y uno que cambia el lookup: la nota lo dice (control)
    L11 insert de Boton2 con un lookup que no existe: la nota dice SOLO el suyo, como de esta edicion
    L12 control: el lint del form los sigue dando todos

  V123: "este StyleLookup tiene estilo" eran dos bucles, y solo la nota sabia de un StyleBook.
  UN lector (Lsp.Styles.LookupsDeForm). Rojas contra b2b7024:
    L13 StyleBook = DM.StyleBook1 en la raiz: sin DSGN-175 (decia "the form has no StyleBook")
    L14 una vista FMX (raiz inherited: el StyleBook de su maestro): sin DSGN-175
    L15 delphi_styles lint de un Sample con su StyleBook (Classic Bluetooth Basic app): sus lookups
        TabItem1Style1/TabItem2Style1 no salen como faltas; el form va en formsWithAStyleBook (STYLE-057)
    L16 control: un form del mismo proyecto SIN StyleBook sigue juzgado (su lookup, en la lista)

  V151: un FRAME FMX toma sus estilos del StyleBook de la form que lo aloja (FMX.Controls: el control
  los busca en Scene.StyleBook, y el padre le pasa su Scene al alojarlo); su .fmx no lo dice. La nota
  decia de un frame "the form takes no StyleBook... FMX then draws the control with its class's own
  style". Quien sabe que la raiz es un frame: su cadena de clases (Lsp.ProjectUnits.RaizDeDesigner,
  la de preview). Rojas contra f6d99ec:
    L17 insert en un frame de un boton con un lookup que no define el estilo por defecto: sin
        DSGN-175; y su lint, tampoco
    L18 delphi_styles lint del proyecto: el frame va en formsWithAStyleBook y su lookup no es una
        falta (UMain, sin StyleBook, sigue juzgado: L16 lo mide en otro proyecto)

  V153: la rama .pas de delphi_styles lint (StyleLookup := 'x' en codigo) juzgaba contra los estilos
  que conoce aunque la form de esa unidad tome los suyos de un StyleBook que no lee, o sea un frame:
  la misma respuesta decia de la form "its StyleLookup values are not judged here" y daba por faltas
  los de su codigo (medido en vivo el 28-oct). El designer de una unidad: su ($R) (InspectUnit). Rojas
  contra c7868bd:
    L19 el .pas de un frame con StyleLookup := 'pasdelmarco': no es una falta
    L20 el .pas de una form con su StyleBook (el Sample): no es una falta
    L21 (control) una unidad sin designer con un StyleLookup := que nada define: sigue siendo falta

  De tests\python\test_lookup_sin_estilo_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TLookupSinEstilo1231 = class(TPrueba)
  strict private
    Original: string;
    PASOriginal: string;
    Dir: string;
    Fmx: string;
    function Lint(const Fmx: string): string;
    function Limpio(const R: string): Boolean;
    function Nota(const R: string; const Lookup: string): Boolean;
    procedure Con_(const Lookup: string; const Extra: string = ''; const Raiz: string = '');
    function LineaCon(const ElTexto: string): string;
    function SinNota(const R: string): Boolean;
    procedure ConCodigo(const Pas: string; const Lookup: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLookupSinEstilo1231.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TLookupSinEstilo1231.Lint(const Fmx: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'lint', 'path', Fmx], 300);
end;

function TLookupSinEstilo1231.Limpio(const R: string): Boolean;
begin
  Result := Abre(R, SN_DESIGNER_LINT_OK_FMT);
end;

function TLookupSinEstilo1231.Nota(const R: string; const Lookup: string): Boolean;
begin
  Result := Es(R, SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT) and R.Contains(Format('''%s''', [Lookup])) and R.Contains('Boton1');
end;

procedure TLookupSinEstilo1231.Con_(const Lookup: string; const Extra: string = ''; const Raiz: string = '');
var
  I: Integer;
begin
  var ElTexto := Original.Replace('StyleLookup = ''buttonstyle''', Format('StyleLookup = ''%s''', [Lookup]));
  if Extra <> '' then
  begin
    I := ElTexto.LastIndexOf('end');
    ElTexto := Copy(ElTexto, 1, I) + Extra + ElTexto.Substring(I);
  end;
  if Raiz <> '' then
  begin
    I := ElTexto.IndexOf(#13#10) + 2;
    ElTexto := Copy(ElTexto, 1, I) + Raiz + ElTexto.Substring(I);
  end;
  EscribeCrudo(Fmx, #$EF#$BB#$BF + AUtf8(ElTexto));
  EscribeCrudo(Dir + '\UMain.pas', PASOriginal);
end;

function TLookupSinEstilo1231.LineaCon(const ElTexto: string): string;
begin
  Exit(ElPrimero(TalCual(Fmx).Split([#13#10]), function(const X: string): Boolean
begin
  Result := X.Contains(ElTexto);
end));
end;

function TLookupSinEstilo1231.SinNota(const R: string): Boolean;
begin
  // not fallo: con una respuesta de texto como_json daba {} y 'error' not in {} pasaba con cualquiera, una negativa o ninguna
  // (revisor de baterias de la 1.27)
  Result := not Fallo(R) and not Es(R, SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT);
end;

procedure TLookupSinEstilo1231.ConCodigo(const Pas: string; const Lookup: string);
var
  T: string;
begin
  T := TalCual(Pas);
  var I := T.LastIndexOf('end.');
  T := Copy(T, 1, I) + Format('procedure PonEstilo(C: TStyledControl);'#13#10'begin'#13#10'  C.StyleLookup := ' +
      '''%s'';'#13#10'end;'#13#10#13#10, [Lookup]) + T.Substring(I);
  EscribeCrudo(Pas, #$EF#$BB#$BF + AUtf8(T));
end;

procedure TLookupSinEstilo1231.Mide;
var
  Estilos: string;
  Faltas: string;
  J: TJson;
  T: string;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  Dir := Base + '\App';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', Dir]);
  Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Fmx := Dir + '\UMain.fmx';
  R := Llama('delphi_designer', ['command', 'insert', 'path', Fmx, 'classname', 'TButton', 'component', 'Boton1', 'props',
    'StyleLookup=buttonstyle']);
  Check('fixture: Boton1 insertado con buttonstyle', R.Replace(' ', '').Contains('"inserted":"Boton1"'), Copy(R, 1, 300));
  Original := TalCual(Fmx);
  Exige(Original.Contains('StyleLookup = ''buttonstyle'''), Original);
  // ...y su unidad: un insert de un caso deja su campo, y el lint del siguiente lo decia
  PASOriginal := Crudo(Dir + '\UMain.pas');
  Con_('estiloquenoexiste');
  R := Lint(Fmx);
  Check('L1 un lookup que no existe: el lint NO dice CLEAN', not Limpio(R), Copy(R, 1, 300));
  Check('L1 ...y la nota DSGN-175 nombra Boton1 y el lookup', Nota(R, 'estiloquenoexiste'), Copy(R, 1, 500));
  Con_('buttonstyle');
  R := Lint(Fmx);
  Check('L2 control: buttonstyle (del estilo por defecto): CLEAN', Limpio(R), Copy(R, 1, 300));
  Con_('');
  R := Lint(Fmx);
  Check('L3 control: StyleLookup vacio (el estilo de su clase): CLEAN', Limpio(R), Copy(R, 1, 300));
  Con_('buttonstyle');
  R := Llama('delphi_designer', ['command', 'set', 'path', Fmx, 'component', 'Boton1', 'prop', 'StyleLookup', 'value',
    'otroquenoexiste']);
  Check('L4 designer set de un lookup que no existe: lo escribe y lleva DSGN-175', not TJson.De(R).Trae('error') and
    Nota(R, 'otroquenoexiste'), Copy(R, 1, 500));
  Con_('buttonstyle');
  R := Llama('delphi_edit', ['path', Fmx, 'old', '    StyleLookup = ''buttonstyle''', 'new', '    StyleLookup = ''tercero''']);
  Check('L5 delphi_edit que escribe un lookup que no existe: sus avisos llevan DSGN-175', Nota(R, 'tercero'), Copy(R, 1, 500));
  Con_('estiloquenoexiste', '  object StyleBook1: TStyleBook'#13#10'    Left = 40'#13#10'    Top = 40'#13#10'  end'#13#10);
  R := Lint(Fmx);
  Check('L6 con un TStyleBook en el form: no se juzga (sin DSGN-175)', SinNota(R), Copy(R, 1, 500));
  // V143: lo que la edicion trae
  Con_('estiloquenoexiste');
  R := Llama('delphi_designer', ['command', 'set', 'path', Fmx, 'component', 'Boton1', 'prop', 'Opacity', 'value', '0.5']);
  Check('L7 designer set de otra propiedad (el lookup ya estaba): sin DSGN-175', SinNota(R), Copy(R, 1, 500));
  var Lin := LineaCon('Opacity');
  R := Llama('delphi_edit', ['path', Fmx, 'old', Lin.Trim, 'new', Lin.Replace('0.5', '0.6').Trim]);
  Check('L8 delphi_edit de una linea sin StyleLookup: sin DSGN-175', SinNota(R), Copy(R, 1, 500));
  Lin := LineaCon('Opacity');
  R := Llama('delphi_edit', ['path', Fmx, 'edits', Lista([Obj(['old', Lin.Trim, 'new', Lin.Replace('0.6', '0.7').Trim])])]);
  Check('L9 la tanda (edits) de una linea sin StyleLookup: sin DSGN-175', SinNota(R), Copy(R, 1, 500));
  Lin := LineaCon('Opacity');
  var I := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', I, 'kind', 'edit', 'path', Fmx, 'old', Lin.Trim, 'new',
    Lin.Replace('0.7', '0.8').Trim]);
  Llama('delphi_changeset', ['command', 'preview', 'id', I]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', I]);
  Check('L10 un changeset de una linea sin StyleLookup: sin DSGN-175', LineaCon('Opacity').Contains('0.8') and SinNota(R),
    Copy(R, 1, 500));
  Lin := LineaCon('estiloquenoexiste');
  I := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', I, 'kind', 'edit', 'path', Fmx, 'old', Lin.Trim, 'new',
    'StyleLookup = ''cuarto''']);
  Llama('delphi_changeset', ['command', 'preview', 'id', I]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', I]);
  Check('L10 ...y uno que cambia el lookup: la nota lo dice (control)', Nota(R, 'cuarto'), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'insert', 'path', Fmx, 'classname', 'TButton', 'component', 'Boton2', 'props',
    'StyleLookup=nuevoquenoexiste']);
  var DELAEdicion := Copy(SF_DESIGNER_LOOKUPS_DE_LA_EDICION.Trim, 1, 30);
  Check('L11 insert de Boton2 con un lookup que no existe: la nota dice SOLO el suyo, como de esta edicion',
    Es(R, SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT) and R.Contains('''nuevoquenoexiste''') and not R.Contains('''cuarto''') and
    R.Contains(DELAEdicion), Copy(R, 1, 700));
  R := Lint(Fmx);
  Check('L12 control: el lint del form los sigue dando todos', R.Contains('''nuevoquenoexiste''') and Nota(R, 'cuarto') and
    not R.Contains(DELAEdicion), Copy(R, 1, 700));
  // V123: un StyleBook que estas lineas no dejan leer
  Con_('estiloquenoexiste', '', '  StyleBook = DM.StyleBook1'#13#10);
  R := Lint(Fmx);
  Check('L13 StyleBook = DM.StyleBook1 en la raiz: sin DSGN-175 (no es "the form has no StyleBook")', SinNota(R),
    Copy(R, 1, 500));
  Con_('buttonstyle');
  var Pas := Dir + '\UMain.pas';
  T := TalCual(Pas);
  Exige(T.Contains('{$R *.fmx}'), T);
  EscribeCrudo(Pas, #$EF#$BB#$BF + AUtf8(StringReplace(T, '{$R *.fmx}', '{$R *.fmx}'#13#10'{$R *.Windows.fmx MSWINDOWS}', [])));
  var Vista := Dir + '\UMain.Windows.fmx';
  EscribeCrudo(Vista, #$EF#$BB#$BF + AUtf8('inherited FormMain_Windows: TFormMain_Windows'#13#10'  inherited Boton1: ' +
      'TButton'#13#10'    StyleLookup = ''devistaquenoexiste'''#13#10'  end'#13#10'end'#13#10));
  R := Lint(Vista);
  Check('L14 una vista FMX (el StyleBook de su maestro): sin DSGN-175', SinNota(R) and not R.Contains('devistaquenoexiste'),
    Copy(R, 1, 500));
  // un Sample con su StyleBook, del BDSCOMMONDIR que pone el rsvars.bat del IDE (como el corpus). Una instalacion sin los
  // Samples no lo trae: L15, L16 y L20 lo dicen (NOTA) y no se miden, como S1 de test_lint_vistas_1202 (era un check rojo y la
  // bateria reventaba al copiarlo)
  var SampleBT := VariableDeRsvars(Srv, 'BDSCOMMONDIR') +
    '\Samples\Object Pascal\Multi-Device Samples\Device Sensors and Services\Bluetooth\Classic Bluetooth Basic app';
  var Bt: string;
  if TDirectory.Exists(SampleBT) then
    Bt := Base + '\bt'
  else
    Bt := '';
  if Bt <> '' then
  begin
    TDirectory.Copy(SampleBT, Bt);
    Estilos := Bt + '\Styles';
    CreaCarpeta(Estilos);
    Escribe(Estilos + '\Uno.style', 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ' +
        '''mibotonstyle'''#13#10'  end'#13#10'end'#13#10);
    EscribeCrudo(Bt + '\Otro.fmx', #$EF#$BB#$BF +
      AUtf8('object F2: TForm'#13#10'  object B: TButton'#13#10'    StyleLookup = ''faltaenotro'''#13#10'  ' +
          'end'#13#10'end'#13#10));
    R := Llama('delphi_styles', ['command', 'lint', 'path', Estilos, 'project', Bt], 300);
    J := TJson.De(R);
    Faltas := J['lookupsWithoutStyle'].Txt;
    Check('L15 el lint de un form con su StyleBook: TabItem1Style1 no es una falta', not Faltas.Contains('TabItem1Style1') and
      not Faltas.Contains('TabItem2Style1'), Faltas);
    Check('L15 ...va en formsWithAStyleBook, con su nota STYLE-057',
      Alguno(J['formsWithAStyleBook'].Textos, function(const X: string): Boolean
begin
  Result := X.EndsWith('Unit1.fmx');
end) and Es(R, SN_STYLES_FORMS_CON_STYLEBOOK), Copy(R, 1, 800));
    Check('L16 control: un form SIN StyleBook del mismo proyecto sigue juzgado', Faltas.Contains('faltaenotro'), Faltas);
  end
  else
    Writeln(Format('NOTA: L15, L16 y L20 no se miden: no esta el Sample con StyleBook de esta instalacion (%s)', [SampleBT]));
  // V151: un frame toma el StyleBook de la form que lo aloja
  Con_('buttonstyle');
  R := Llama('delphi_create', ['kind', 'frame-fmx', 'name', 'UMarco', 'project', Dir + '\App.dproj']);
  Check('fixture: el frame UMarco creado', R.Contains('UMarco') and not TJson.De(R).Trae('error'), Copy(R, 1, 300));
  var Marco := Dir + '\UMarco.fmx';
  R := Llama('delphi_designer', ['command', 'insert', 'path', Marco, 'classname', 'TButton', 'component', 'BotonMarco',
    'props', 'StyleLookup=delanfitrion']);
  Check('L17 insert en un frame con un lookup del StyleBook de su anfitrion: escrito y sin DSGN-175',
    R.Replace(' ', '').Contains('"inserted":"BotonMarco"') and not Es(R, SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT), Copy(R, 1, 700));
  R := Lint(Marco);
  Check('L17 ...y el lint del frame, tampoco', SinNota(R) and not R.Contains('delanfitrion'), Copy(R, 1, 500));
  var EstilosApp := Dir + '\Styles';
  CreaCarpeta(EstilosApp);
  Escribe(EstilosApp + '\Uno.style', 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ' +
      '''mibotonstyle'''#13#10'  end'#13#10'end'#13#10);
  R := Llama('delphi_styles', ['command', 'lint', 'path', EstilosApp, 'project', Dir], 300);
  J := TJson.De(R);
  Faltas := J['lookupsWithoutStyle'].Txt;
  Check('L18 delphi_styles lint: el lookup del frame no es una falta', not Faltas.Contains('delanfitrion'), Faltas);
  Check('L18 ...y el frame va en formsWithAStyleBook, con STYLE-057',
    Alguno(J['formsWithAStyleBook'].Textos, function(const X: string): Boolean
begin
  Result := X.EndsWith('UMarco.fmx');
end) and Es(R, SN_STYLES_FORMS_CON_STYLEBOOK), Copy(R, 1, 800));
  // V153: el codigo de una unidad cuya form toma un StyleBook que no se lee
  ConCodigo(Dir + '\UMarco.pas', 'pasdelmarco');
  var Plano := Dir + '\UPlano.pas';
  EscribeCrudo(Plano, #$EF#$BB#$BF + AUtf8('unit ' +
      'UPlano;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  ConCodigo(Plano, 'pasplano');
  R := Llama('delphi_styles', ['command', 'lint', 'path', EstilosApp, 'project', Dir], 300);
  Faltas := TJson.De(R)['lookupsWithoutStyle'].Txt;
  Check('L19 el .pas de un frame: su StyleLookup := no es una falta', not Faltas.Contains('pasdelmarco'), Faltas);
  Check('L21 (control) una unidad sin designer: su StyleLookup := sigue siendo falta', Faltas.Contains('pasplano'), Faltas);
  // L22 (dirigido de Hermes de la 1.29): una falta casi bien escrita trae el nombre que SI hay, como la linea de
  // delphi_designer lint (el mismo helper); una lejos de todos, sin el
  EscribeCrudo(Dir + '\UCasi.fmx', #$EF#$BB#$BF +
    AUtf8('object F3: TForm'#13#10'  object B3: TButton'#13#10'    StyleLookup = ''mibotonstile'''#13#10'  ' +
        'end'#13#10'end'#13#10));
  R := Llama('delphi_styles', ['command', 'lint', 'path', EstilosApp, 'project', Dir], 300);
  var FaltasJ := TJson.De(R)['lookupsWithoutStyle'];
  // agrupadas por carpeta y fichero (dir -> files -> hits), como cualquier lista de rutas del servidor
  var Hits: TArray<TJson> := nil;
  for var G in FaltasJ.Lista do
    Hits := Hits + G.Hondo(['files', 'hits']);
  var Casi := LosQue(Hits, function(const X: TJson): Boolean
begin
  Result := X['lookup'].Txt = 'mibotonstile';
end);
  var Lejos := LosQue(Hits, function(const X: TJson): Boolean
begin
  Result := X['lookup'].Txt = 'pasplano';
end);
  Check('L22 delphi_styles lint: la falta casi bien escrita trae didYouMean mibotonstyle; una lejana, no. ROJO contra ' +
      '28ddda3f', (Length(Casi) = 1) and (Casi[0]['didYouMean'].Txt = 'mibotonstyle') and (Length(Lejos) = 1) and
    not Lejos[0].Trae('didYouMean'), Copy(FaltasJ.Txt, 1, 800));
  Borra(Dir + '\UCasi.fmx');
  if Bt <> '' then
  begin
    ConCodigo(Bt + '\Unit1.pas', 'pasdelsample');
    R := Llama('delphi_styles', ['command', 'lint', 'path', Estilos, 'project', Bt], 300);
    Faltas := TJson.De(R)['lookupsWithoutStyle'].Txt;
    // ...en una respuesta que juzga: la falta de Otro.fmx (L16) sigue en la misma lista; sin ella, "no es una falta" pasaba
    // con un lint fallido ('null') (revisor de baterias de la 1.27)
    Check('L20 el .pas de una form con su StyleBook: no es una falta', not Faltas.Contains('pasdelsample') and
      Faltas.Contains('faltaenotro'), Faltas);
  end;
end;

initialization
  Apunta('lookup_sin_estilo_1231', 'lookup sin estilo 1.23.1 (V75, V123, V143, V151, V153)', TLookupSinEstilo1231);

end.
