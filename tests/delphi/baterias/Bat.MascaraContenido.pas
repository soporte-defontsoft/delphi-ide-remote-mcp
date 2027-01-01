unit Bat.MascaraContenido;

{ E2E battery - el CONTENIDO de un fichero no se enmascara (4-oct-2026).

  The server's drive letters travel as virtual units (srvd:), and the outbound
  filter rewrites them in every textual result - except the CONTENT of a
  file, which must reach the agent verbatim: an anchor copied from it has to
  match the disk. delphi_read, delphi_search and the echo of delphi_edit were
  exempt; the tools below masked the content too, so a line 'R := 'C:\datos';'
  came back as 'srvc:\datos' and an anchor copied from it never matched:

    M1  delphi_symbols of a folder: the declarations (decl, uses) verbatim,
        the paths masked
    M2  delphi_symbols of a file (mode=full): the declarations verbatim
    M3  delphi_hover: the code block verbatim, the link masked
    M4  delphi_references: the line of each use (text, anchor) verbatim, the
        paths masked
    M5  delphi_rename_symbol preview: the line of each change verbatim
    M6  delphi_changeset: the real line of a staged fragment that is not on
        its line (EDIT-007, CitaDeLinea) verbatim, the path masked (the
        changeset is not an echo tool: the whole refusal was masked)

  And the filter no longer guesses by the shape of a line: only the citations
  the tool composed in THAT call (Lsp.Mascara.CitaDeLinea) pass (the unit test
  LaFilaDeUnaTandaDejaElDiscoComoEsta measures the line that only looks like
  one). Every check was seen red against the 1.12.1 exe.

  And the way IN (B-9, 10-oct-2026): what is written INSIDE a file is content
  (the [Contenido] mark) and the entry gate does not expand its virtual unit;
  value / props / state of delphi_designer are the declared exception - the
  designer expands the TEXT of each value, because a path literal in a form
  has to work at run time (it was a list of names, PARAMS_CON_CONTENIDO):

    M7   delphi_textedit: a new that starts with the virtual unit, verbatim
    M8   vault_patch: old_text / new_text verbatim (expanded: old_text did not
         match its note)
    M9   delphi_report: body, the alias of message, verbatim (it was expanded
         while message was not)
    M10  delphi_designer set: a quoted value, a value inside props and a bare
         one land in the .dfm as the REAL path (quoted or in props it landed
         as srvX:)

  M8, M9, M10 and M10b were seen red against 112a311; M7 and M10c against a
  mutant without the mark of textedit's new and without the designer's
  expansion. And from its reviewer (10-oct-2026):

    M7b-M7g  the rest of the editing family, so that a mark taken off one
         parameter goes red: old/new and fragment of delphi_edit, a changeset
         edit, vault_append, vault_create and the create of delphi_textedit
    M10d the state of preview is drawn with the real drive (the PNG of
         srvX: plus datos is the PNG of X: plus datos; the control with another text
         is not)
    M11  an alias with the declared name empty (root='' + path=srvX:...):
         one key left - there were two behind DuplicateArgDenied and the tool
         read the empty or unexpanded one (GUARD-023, a short 8.3 path)
    M12  vault_search with nothing found echoes the pattern masked (it said
         "No results for C:" and the rest)

  De tests\python\test_mascara_contenido.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TMascaraContenido = class(TPrueba)
  strict private
    DFM_2: string;
    FormasBase: TArray<string>;
    PRJ: string;
    Virtual_: string;
    function RutaEnmascarada(const T: string): Boolean;
    function Dfm: string;
    function Dibujo(const Estado: string; const Nombre: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TMascaraContenido.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ las rutas de la respuesta van con la unidad virtual, y la del proyecto no sale con la letra real en ninguna de sus formas }
function TMascaraContenido.RutaEnmascarada(const T: string): Boolean;
begin
  Result := T.Contains(Virtual_) and not Alguno(FormasBase, function(const F: string): Boolean
begin
  Result := TRegEx.IsMatch(T, F);
end);
end;

function TMascaraContenido.Dfm: string;
begin
  Result := TextoUtf8(DFM_2);
end;

function TMascaraContenido.Dibujo(const Estado: string; const Nombre: string): string;
begin
  var Png := PRJ + '\' + Nombre;
  Llama('delphi_designer', ['command', 'preview', 'path', DFM_2, 'inline', False, 'out', Png, 'state', 'Button1.Caption=' +
    Estado]);
  if Existe(Png) then
    Result := Crudo(Png)
  else
    Result := '';
end;

procedure TMascaraContenido.Mide;
begin
  // M10d dibuja
  // un vault, fuera de la jaula como siempre (M8)
  var Vault := OtraCarpeta('mascara_contenido_vault');
  Escribe(Vault + '\AGENTS-VAULT.md', Crlf('# Reglas'#10));
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'], 300);
  // la letra REAL de la raiz de la bateria
  var Real_ := Copy(Base, 1, 1).ToUpper + ':\';
  Virtual_ := Virtual(Copy(Base, 1, 1).ToUpper + ':') + '\';
  Writeln('== mascara-contenido battery ==');
  PRJ := Base + '\P';
  var DPR := PRJ + '\P.dpr';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', PRJ]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  Llama('delphi_create', ['kind', 'unit', 'name', 'URuta', 'project', DPR]);
  var U := PRJ + '\URuta.pas';
  var LineaRuta := '  RUTA = ''' + Real_ + 'datos'';';
  var SRC := '''
    unit URuta;

    interface

    const

    ''' + LineaRuta + #10#10'function Lee: string;'#10#10'implementation'#10#10'function Lee: string;'#10'begin'#10'  Result := RUTA + ''' + Real_ + '''
    otro';
    end;

    end.

    ''';
  EscribeCrudo(U, #$EF#$BB#$BF + AUtf8(Crlf(SRC)));
  var Err: string;
  var Ok := Construye(Srv, PRJ + '\P.dproj', Err);
  Exige(Ok, Err);
  var LasLineas := SRC.Split([#10]);
  var LRuta := IndexStr(LineaRuta, LasLineas);
  var LUSO := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains('Result := RUTA');
end);
  // la raiz de la bateria en TODAS sus formas con la letra real: corta (8.3, como viene del %TEMP%), larga (la que escribe el
  // servidor) y escapadas en JSON. Solo la corta, y el servidor escribe la larga: "no aparece" pasaba siempre (revisor de
  // baterias, 18-oct-2026). Precedida de una letra no cuenta: srvc:\ acaba en c:\ y es la ruta YA enmascarada
  FormasBase := nil;
  for var Una in [Base, Larga(Base), Corta(Base)] do
    if Una <> '' then
      FormasBase := FormasBase + ['(?i)(?<![A-Za-z])' + TRegEx.Escape(Una),
        '(?i)(?<![A-Za-z])' + TRegEx.Escape(Una.Replace('\', '\\'))];
  // M1 / M2: symbols
  R := Llama('delphi_symbols', ['path', PRJ]);
  var D := TJson.De(R);
  var Decls: TArray<string> := nil;
  for var Suya in DeCadaGrupo(D, 'units') do
    Decls := Decls + Suya.TextosDe(['declares', 'decl']);
  Check('M1 symbols de carpeta: la declaracion TAL CUAL (con la letra real) y las rutas enmascaradas',
    MatchStr('RUTA = ''' + Real_ + 'datos'';', Decls) and RutaEnmascarada(R), Copy(Junta(Decls), 1, 300) + ' | ' + Copy(R, 1, 300));
  R := Llama('delphi_symbols', ['path', U, 'mode', 'full']);
  Check('M2 symbols de un fichero (full): la declaracion TAL CUAL',
    R.Contains('RUTA = ''' + Real_.Replace('\', '\\') + 'datos'';') and not R.Contains(Virtual_.Replace('\', '\\') + 'datos'),
    Copy(R, 1, 400));
  // M3: hover
  R := Llama('delphi_hover', ['path', U, 'line', LRuta, 'character', 4]);
  var Codigo: string;
  if R.Contains('```') then
    Codigo := R.Substring(R.IndexOf('```'), R.LastIndexOf('```') - (R.IndexOf('```')))
  else
    Codigo := '';
  Check('M3 hover: el bloque de codigo TAL CUAL, el enlace enmascarado', Codigo.Contains(Real_ + 'datos') and
    not R.Contains(Virtual_ + 'datos') and not TRegEx.Match(R, Format('file:///%s%%3A', [Copy(Base, 1, 1)]),
    [roIgnoreCase]).Success, Copy(R, 1, 400));
  // M4: references
  D := TJson.De(Llama('delphi_references', ['path', U, 'line', LUSO, 'character', LasLineas[LUSO].IndexOf('RUTA') + 1]));
  var Conf := Aciertos(D, 'confirmed');
  // la linea tal cual (1.15.0: text, sin anchor)
  var Textos := Cada(Conf, function(const CLeido: TJson): string
begin
  Result := CLeido['text'].Txt;
end);
  Check('M4 references: la linea de cada uso TAL CUAL (un ancla) y las rutas enmascaradas', MatchStr(LineaRuta, Textos) and
    Todos(Conf, function(const CLeido: TJson): Boolean
begin
  Result := CLeido['path'].Trae(Virtual_);
end) and (Conf <> nil), Copy(D.Txt, 1, 500));
  // M5: rename preview
  D := TJson.De(Llama('delphi_rename_symbol', ['path', U, 'line', LRuta, 'character', 3, 'newname', 'RUTA2']));
  var Chg := Aciertos(D, 'changes');
  var Anclas := Cada(Chg, function(const CLeido: TJson): string
begin
  Result := CLeido['text'].Txt;
end);
  Check('M5 rename preview: la linea de cada cambio TAL CUAL', MatchStr(LineaRuta, Anclas) and
    Todos(Chg, function(const CLeido: TJson): Boolean
begin
  Result := CLeido['path'].Trae(Virtual_);
end) and (Chg <> nil), Copy(D.Txt, 1, 500));
  // M6: la pista de changeset
  var Cs := Llama('delphi_changeset', ['command', 'begin']);
  var Cid := TRegEx.Match(Cs, 'CHANGESET (\S+) opened').Groups[1].Value;
  // un fragmento se resuelve al apilarlo: si no esta en su linea, la negativa cita la linea real (el preview de un 'old' que
  // no casa solo dice NOT FOUND)
  R := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', U, 'fragment', 'no-esta', 'new', 'x',
    'atline', LRuta + 1]);
  // (la negativa no nombra ruta: que no salga la raiz real en ninguna forma)
  Check('M6 changeset: la linea real de la negativa TAL CUAL y la ruta enmascarada', Rechazado(R) and
    TRegEx.Match(R, Format('(?m)^\s+%d\|%s$', [LRuta + 1, TRegEx.Escape(LineaRuta)])).Success and
    not Alguno(FormasBase, function(const F: string): Boolean
begin
  Result := TRegEx.IsMatch(R, F);
end), Copy(R, 1, 600));
  Llama('delphi_changeset', ['command', 'rollback', 'id', Cid]);
  // M7..M10: la ENTRADA (B-9)
  var TXT := PRJ + '\notas.txt';
  Escribe(TXT, 'uno'#10);
  R := Llama('delphi_textedit', ['path', TXT, 'old', 'uno', 'new', Virtual_ + 'datos']);
  var T := TextoUtf8(TXT);
  Check('M7 textedit: un new que empieza por la unidad virtual se escribe TAL CUAL (es contenido)',
    T.Contains(Virtual_ + 'datos') and not T.Contains(Real_ + 'datos'), Copy(R, 1, 200) + ' | ' + T);
  var Nota := Vault + '\nota.md';
  Escribe(Nota, '# Nota'#10#10'ruta: ' + Virtual_ + 'vieja'#10);
  R := Llama('vault_patch', ['path', 'nota.md', 'old_text', Virtual_ + 'vieja', 'new_text', Virtual_ + 'nueva']);
  T := TextoUtf8(Nota);
  Check('M8 vault_patch: old_text y new_text con la unidad virtual casan con la nota y se escriben TAL CUAL',
    T.Contains('ruta: ' + Virtual_ + 'nueva'), Copy(R, 1, 300) + ' | ' + T);
  R := Llama('delphi_report', ['body', Virtual_ + 'por el apodo', 'title', 'b9']);
  var Informes := Cada(Ficheros(ExtractFileDir(Exe) + '\' + INFORMES, '*.md', True), function(F: string): string
begin
  Result := TextoUtf8(F);
end);
  Check('M9 report: body, el apodo de message, es contenido: su unidad virtual se guarda TAL CUAL',
    Alguno(Informes, function(const I: string): Boolean
begin
  Result := I.Contains(Virtual_ + 'por el apodo');
end), Copy(R, 1, 200) + ' | ' + Copy(Junta(Informes), 1, 300));
  DFM_2 := PRJ + '\UHint.dfm';
  EscribeCrudo(PRJ + '\UHint.pas', #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UHint;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

    type
      TFormHint = class(TForm)
        Button1: TButton;
      end;

    var
      FormHint: TFormHint;

    implementation

    {$R *.dfm}

    end.

    ''')));
  Escribe(DFM_2, Crlf('''
    object FormHint: TFormHint
      Left = 0
      Top = 0
      Caption = 'Hint'
      ClientHeight = 120
      ClientWidth = 240
      TextHeight = 15
      object Button1: TButton
        Left = 16
        Top = 16
        Width = 120
        Height = 25
        Caption = 'Button1'
        TabOrder = 0
      end
    end

    '''));
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM_2, 'component', 'Button1', 'prop', 'Hint', 'value', '''' +
    Virtual_ + 'pista.txt''']);
  Check('M10 designer set value=''srvX:...'' entre comillas: el .dfm lleva la ruta REAL (la excepcion declarada)',
    Dfm.Contains('Hint = ''' + Real_ + 'pista.txt'''), Copy(R, 1, 300) + ' | ' + Dfm);
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM_2, 'component', 'Button1', 'props', 'Hint=''' + Virtual_ +
    'otra.txt'';Caption=Boton']);
  Check('M10b ...y dentro de props, valor a valor', Dfm.Contains('Hint = ''' + Real_ + 'otra.txt''') and
    Dfm.Contains('Caption = ''Boton'''), Copy(R, 1, 300) + ' | ' + Dfm);
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM_2, 'component', 'Button1', 'prop', 'Hint', 'value', Virtual_ +
    'tercera.txt']);
  Check('M10c ...y sin comillas, como antes (ya no la expande la puerta: la expande el disenador)',
    Dfm.Contains('Hint = ''' + Real_ + 'tercera.txt'''), Copy(R, 1, 300) + ' | ' + Dfm);
  var Virt := Dibujo(Virtual_ + 'datos', 'v.png');
  var Real_Leido := Dibujo(Real_ + 'datos', 'r.png');
  var Otra := Dibujo('otra', 'o.png');
  Check('M10d el state de preview se dibuja con la letra REAL: srvX:\datos da el PNG de X:\datos (y otro texto, otro)',
    (Virt <> '') and (Virt = Real_Leido) and (Otra <> Real_Leido),
    Format('%d %d %d bytes', [Length(Virt), Length(Real_Leido), Length(Otra)]));
  // M7b..M7g: el resto de la familia de edicion (revisor de B-9: quitar una marca no ponia nada en rojo) ----
  var UC := PRJ + '\UContenido.pas';
  Escribe(UC, Crlf('''
    unit UContenido;

    interface

    implementation

    {

    ''' + Virtual_ + 'vieja'#10 + Virtual_ + '''
    frag
    }

    end.

    '''));
  R := Llama('delphi_edit', ['path', UC, 'old', Virtual_ + 'vieja', 'new', Virtual_ + 'nueva']);
  T := TextoUtf8(UC);
  Check('M7b delphi_edit: old y new con la unidad virtual casan y se escriben TAL CUAL', T.Contains(Virtual_ + 'nueva') and
    not T.Contains(Real_ + 'nueva'), Copy(R, 1, 300) + ' | ' + T);
  R := Llama('delphi_edit', ['path', UC, 'fragment', Virtual_ + 'frag', 'atline', 9, 'new', Virtual_ + 'trozo']);
  T := TextoUtf8(UC);
  Check('M7c delphi_edit fragment: el trozo con la unidad virtual casa y se escribe TAL CUAL',
    T.Contains(Virtual_ + 'trozo') and not T.Contains(Real_ + 'trozo'), Copy(R, 1, 300) + ' | ' + T);
  Cs := Llama('delphi_changeset', ['command', 'begin']);
  Cid := TRegEx.Match(Cs, 'CHANGESET (\S+) opened').Groups[1].Value;
  R := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', TXT, 'old', Virtual_ + 'datos', 'new',
    Virtual_ + 'cambio']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  var R2 := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  T := TextoUtf8(TXT);
  Check('M7d changeset edit: old y new con la unidad virtual, TAL CUAL', T.Contains(Virtual_ + 'cambio') and
    not T.Contains(Real_ + 'cambio'), Copy(R, 1, 200) + ' | ' + Copy(R2, 1, 200) + ' | ' + T);
  R := Llama('vault_append', ['path', 'nota.md', 'content', Virtual_ + 'anadida']);
  T := TextoUtf8(Nota);
  Check('M7e vault_append: el contenido con la unidad virtual, TAL CUAL', T.Contains(Virtual_ + 'anadida') and
    not T.Contains(Real_ + 'anadida'), Copy(R, 1, 200) + ' | ' + T);
  R := Llama('vault_create', ['path', 'creada.md', 'content', Virtual_ + 'creada'#10]);
  var Cr := Vault + '\creada.md';
  if Existe(Cr) then
    T := TextoUtf8(Cr)
  else
    T := '';
  Check('M7f vault_create: el contenido con la unidad virtual, TAL CUAL', T.StartsWith(Virtual_ + 'creada'), Copy(R, 1, 200) +
    ' | ' + T);
  var Tc := PRJ + '\creado.txt';
  R := Llama('delphi_textedit', ['path', Tc, 'create', True, 'content', Virtual_ + 'creado']);
  if Existe(Tc) then
    T := TextoUtf8(Tc)
  else
    T := '';
  Check('M7g textedit create: el contenido con la unidad virtual, TAL CUAL', T.StartsWith(Virtual_ + 'creado'),
    Copy(R, 1, 200) + ' | ' + T);
  // M11: un apodo con el nombre declarado VACIO (revisor de B-9) (la forma LARGA: con un ~ en la ruta -el %TEMP% de esta
  // maquina lo lleva- la puerta alargaba ese par y el fallo no se veia; sin el, GUARD-023)
  R := Llama('delphi_list', ['root', '', 'path', Virtual(Larga(PRJ))]);
  Check('M11 root="" + path=srvX:... (apodo): una clave, la expandida - lista la carpeta, sin GUARD-023',
    R.Contains('P.dpr') and not Fallo(R), Copy(R, 1, 300));
  var Larga_ := Base + '\CarpetaConNombreLargo';
  CreaCarpeta(Larga_);
  EscribeDos(Larga_ + '\ULarga.pas', '''
    unit ULarga;
    interface
    implementation
    end.

    ''');
  var C := Corta(Larga_);
  if (C <> '') and (C <> Larga_) then
  begin
    R := Llama('delphi_list', ['root', '', 'path', C]);
    Check('M11b ...y una ruta 8.3 por el apodo llega LARGA a la tool (la puerta la alarga)',
      R.Contains('CarpetaConNombreLargo') and R.Contains('ULarga.pas'), Copy(R, 1, 300));
  end
  else
    Writeln('  NOTA M11b: este volumen no da nombres 8.3; no se mide');
  // M12: vault_search sin resultados ensena el patron ENMASCARADO
  R := Llama('vault_search', ['pattern', Virtual_ + 'nadaquebuscar']);
  Check('M12 vault_search: el patron de "sin resultados" sale con la unidad virtual, no con la letra real',
    not R.Contains(Real_ + 'nadaquebuscar') and R.Contains(Virtual_ + 'nadaquebuscar'), Copy(R, 1, 300));
  Cierra(Srv);
  // con el servidor va su caja de paquetes: cien megas (V65 de la 1.24)
end;

initialization
  Apunta('mascara_contenido', 'mascara-contenido battery', TMascaraContenido);

end.
