unit Bat.Identificadores;

{ E2E battery - EL identificador (Lsp.Pascal), 4-oct-2026.

  A Pascal identifier is a letter of ANY alphabet or _, then letters, digits
  or _ (the compiler's rule and the RTL's IsValidIdent): AnadirLineaTexto
  written with its n-tilde, lblDireccion with its accent. The RTL's TRegEx
  compiles without PCRE_UCP, so \w, \b and [A-Za-z] only see ASCII, and the
  server wrote its identifiers that way in some sixty regexes and three
  character classifiers. Measured that day: 124 units of David's projects
  with 6,789 such names. What it broke, and what each check here measures
  through the real server:

  - rename_symbol: the new name was refused, and the identifier under the
    cursor was a piece of the name;
  - INSERT of a method: the name of 'procedure AnadirX' was 'A', so the two
    "already there" looks searched for a routine A and the second insert
    wrote a duplicate;
  - a unit with an accented name: refused by add-unit (CFG-038), and its
    entry in the .dpr, rewritten by a move, kept the tail of the old name
    (since V19 a move rewrites nothing: the entry is rewritten by
    fix-references, through the same writer, RenameProjectUnit);
  - delphi_search wholeword: a piece of a name followed by an accented
    letter counted as a whole word;
  - check-binding: an accented handler was never read;
  - what dcc reads as an identifier is wider than "a letter": any non-ASCII
    character of the basic plane (measured: Col·lecció with its middle
    dot, a euro sign, a no-break space compile; a letter outside the basic
    plane does not), and the first version of the lexicon (\p(L)) split them;
  - and the echo of a rolled-back batch of delphi_edit / delphi_textedit:
    the line re-read from the disk went through the drive mask, so a
    '[^\s:]' came back as '[^\srv0:]' and the hint was no anchor. What the
    agent typed is still masked.

  De tests\python\test_identificadores.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  ANADIR = 'AñadirLineaTexto';
  AGREGAR = 'AgregarLínea';
  TAMANO = 'Tamaño';
  ARBOL = 'UÁrbol';
  BOTON = 'Botón';
  CAFE = 'Café';
  COL = 'Col·lecció';

type
  TIdentificadores = class(TPrueba)
  strict private
  public
    procedure Mide; override;
  end;


procedure TIdentificadores.Mide;
var
  Ok: Boolean;
  Err: string;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  // los de la casa (mcp_cliente): el JSON de una tool, un fichero (vacio si no existe) y un build
  // AnadirLineaTexto, con su enye
  // el nombre nuevo, con su i acentuada
  // UArbol, con su A acentuada
  Writeln('== identificadores battery ==');
  var PRJ := Base + '\Ident';
  var DPR := PRJ + '\Ident.dpr';
  var Dproj := PRJ + '\Ident.dproj';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Ident', 'dir', PRJ]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UTexto', 'project', DPR]);
  Exige(Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT), R);
  var Utexto := PRJ + '\UTexto.pas';
  EscribeCrudo(Utexto, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UTexto;

    interface

    type
      TComunicador = class
      public
        procedure Base;
      end;

    function %(a)s(const S: string): string;
    function %(t)s(const S: string): Integer;

    implementation

    procedure TComunicador.Base;
    begin
    end;

    function %(a)s(const S: string): string;
    begin
      Result := S + sLineBreak;
    end;

    function %(t)s(const S: string): Integer;
    begin
      Result := Length(%(a)s(S));
    end;

    end.

    '''.Replace('%(a)s', ANADIR).Replace('%(t)s', TAMANO))));
  var S := TalCual(DPR);
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(StringReplace(S, 'begin', Format('begin'#10'  Writeln(%s(''x''));', [TAMANO]), [])));
  Ok := Construye(Srv, Dproj, Err);
  Check('fixture: el proyecto con identificadores acentuados COMPILA (dcc los acepta)', Ok, Err);
  // I1 rename_symbol: el nombre nuevo y el de debajo del cursor
  var LasLineas := TalCual(Utexto).Replace(#13#10, #10).Split([#10]);
  var Li := IndiceDe(LasLineas, function(const LLeido: string): Boolean
begin
  Result := LLeido.StartsWith('function ' + ANADIR);
end);
  var J := TJson.De(Llama('delphi_rename_symbol', ['path', Utexto, 'line', Li, 'character', 9 + 3, 'newname', AGREGAR]));
  Check('I1 rename: el simbolo de debajo del cursor es el nombre ENTERO (con A-Z a mano era un trozo)',
    J['symbol'].Txt = ANADIR, Copy(J.Txt, 1, 400));
  Check('I1b rename: un nombre nuevo con acento es legal (se negaba con RENAME-BAD-IDENT)', J['applicable'].Si and
    not Alguno(J['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_BAD_IDENT_FMT);
end), Copy(J.Txt, 1, 400));
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Utexto, 'line', Li, 'character', 9 + 3, 'newname', AGREGAR, 'mode',
    'apply']));
  var U := TalCual(Utexto);
  Check('I1c rename apply: las tres apariciones cambian y no queda la vieja', J['applied'].Si and (Veces(AGREGAR, U) = 3) and
    not U.Contains(ANADIR), Copy(J.Txt, 1, 300) + ' | ' + Copy(U, 1, 400));
  Ok := Construye(Srv, Dproj, Err);
  Check('I1d ...y el proyecto COMPILA', Ok, Err);
  // I2 INSERT de un metodo con acento, dos veces
  R := Llama('delphi_edit', ['path', Utexto, 'insert', 'metodo', 'inclass', 'TComunicador', 'code',
    'procedure AñadirSaludo;'#10'begin'#10'end;']);
  U := TalCual(Utexto);
  Check('I2 insert=metodo con enye: las dos mitades', Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    U.Contains('procedure AñadirSaludo;') and U.Contains('procedure TComunicador.AñadirSaludo;'), Copy(R, 1, 300));
  var Antes := Crudo(Utexto);
  R := Llama('delphi_edit', ['path', Utexto, 'insert', 'metodo', 'inclass', 'TComunicador', 'code',
    'procedure AñadirSaludo;'#10'begin'#10'end;']);
  Check('I2b el segundo INSERT ve que ya esta entero y no escribe (su nombre era "A")', Rechazado(R) and
    Es(R, SR_EDIT_EXISTE_ENTERO_DECLARACION_LINEA_FMT) and (Crudo(Utexto) = Antes), Copy(R, 1, 300));
  Ok := Construye(Srv, Dproj, Err);
  Check('I2c ...y el proyecto COMPILA', Ok, Err);
  // I3 una unit de nombre acentuado: crear, usar, mover
  R := Llama('delphi_create', ['kind', 'unit', 'name', ARBOL, 'project', DPR]);
  var DprLeido := TalCual(DPR);
  Check('I3 create unit acentuada: creada y dada de alta en el .dpr (CFG-038 la negaba)',
    Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and Es(R, SN_UNIT_ADDED_FMT) and
    DprLeido.Contains(Format('%s in ''%s.pas''', [ARBOL, ARBOL])), Copy(R, 1, 300) + ' | ' + DprLeido);
  R := Llama('delphi_edit', ['path', Utexto, 'adduses', ARBOL, 'section', 'implementation']);
  Check('I3b adduses de la unit acentuada', Abre(R, SN_ADDUSES_ADDED_FMT) and TalCual(Utexto).Contains(ARBOL), Copy(R, 1, 300));
  // desde V19 (1.23) un move no reescribe nada (como el operador): la nota nombra el .dpr, y la entrada la reescribe fix-
  // references, por el MISMO escritor (RenameProjectUnit) que la dejaba con la cola de la vieja
  var SUB := PRJ + '\sub';
  var DprAntes := TalCual(DPR);
  var CabAntes := TalCual(PRJ + '\' + ARBOL + '.pas');
  R := Llama('delphi_move', ['path', PRJ + '\' + ARBOL + '.pas', 'dest', SUB + '\' + ARBOL + '.pas']);
  Check('I3c move a una subcarpeta: nada reescrito (el .dpr y la cabecera) y la nota nombra el .dpr',
    Abre(R, SK_MOVE_MOVIDO_FMT) and (TalCual(DPR) = DprAntes) and (TalCual(SUB + '\' + ARBOL + '.pas') = CabAntes) and
    Es(R, SN_REFERENCIAS_CRUZAN_FMT) and R.Contains('Ident.dpr'), Copy(R, 1, 600));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'fix-references']);
  DprLeido := TalCual(DPR);
  var Entrada := Cada(LosQue(DprLeido.Split([#10]), function(const LLeido: string): Boolean
begin
  Result := LLeido.Contains(ARBOL);
end), function(LLeido: string): string
begin
  Result := LLeido.Trim;
end);
  Check('I3d fix-references: la entrada del .dpr es la nueva ENTERA, sin la cola de la vieja pegada',
    Abre(R, SN_ARREGLA_FMT) and (Length(Entrada) = 1) and
    TRegEx.IsMatch(Entrada[0], Format('\A%s in ''sub\\%s\.pas''[,;]\z', [ARBOL, ARBOL])), Copy(R, 1, 300) + ' | ' +
    DprLeido);
  Ok := Construye(Srv, Dproj, Err);
  Check('I3e ...y el proyecto COMPILA', Ok, Err);
  // la MISMA unit escrita con otra caja de su acento (dcc la toma por la misma, medido): adduses no la vuelve a anadir (con
  // SameText, solo A-Z, la anadia y el build caia con E2004)
  R := Llama('delphi_edit', ['path', Utexto, 'adduses', 'UáRBOL', 'section', 'implementation']);
  U := TalCual(Utexto);
  Check('I3f adduses de la misma unit con otra caja del acento: no se duplica',
    (Length(Todas(U.ToLower, Format('\b%s\b', [ARBOL.ToLower]))) = 1) and not Fallo(R), Copy(R, 1, 300) + ' | ' + Cola(U, 300));
  // I4 delphi_search wholeword
  J := TJson.De(Llama('delphi_search', ['root', PRJ, 'query', 'Tama', 'wholeword', True]));
  Check(Format('I4 search wholeword: "Tama" no es una palabra entera dentro de "%s"', [TAMANO]), J['total'].Num = 0,
    Copy(J.Txt, 1, 300));
  J := TJson.De(Llama('delphi_search', ['root', PRJ, 'query', TAMANO, 'wholeword', True]));
  Check('I4b ...y el nombre entero si lo es', J['total'].Num(0) >= 3, Copy(J.Txt, 1, 300));
  // la mascara de fichero de delphi_search tambien admite letras de cualquier alfabeto: ahora hay units acentuadas (se negaba
  // con ^[\w*?.\-]+$)
  R := Llama('delphi_search', ['root', PRJ, 'query', 'unit', 'pattern', ARBOL + '*.pas']);
  Check(Format('I4c search con una mascara acentuada (%s*.pas)', [ARBOL]), not Fallo(R) and (TJson.De(R)['total'].Num(0) >= 1),
    Copy(R, 1, 300));
  // I5 check-binding con un manejador acentuado
  var FP := PRJ + '\UBoton.pas';
  var FD := PRJ + '\UBoton.dfm';
  EscribeCrudo(FP, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UBoton;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, System.Classes;

    type
      TFormBoton = class(TForm)
        btnUno: TButton;
        btnDos: TButton;
        procedure %(b)sClick(Sender: TObject);
      end;

    implementation

    {$R *.dfm}

    procedure TFormBoton.%(b)sClick(Sender: TObject);
    begin
    end;

    end.

    '''.Replace('%(b)s', BOTON))));
  EscribeCrudo(FD, #$EF#$BB#$BF + AUtf8(Crlf('''
    object FormBoton: TFormBoton
      object btnUno: TButton
        OnClick = %(b)sClick
      end
      object btnDos: TButton
        OnClick = %(b)sFalta
      end
    end

    '''.Replace('%(b)s', BOTON))));
  var D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', FD]));
  var Sin := string.Join(' ', D['eventsWithoutMethod'].Textos);
  Check('I5 check-binding: el manejador acentuado que no existe se avisa (la linea no se leia)', Sin.Contains(BOTON + 'Falta'),
    Copy(D.Txt, 1, 500));
  Check('I5b ...y el que existe no (su nombre se leia hasta el acento)', (D['form'].Txt = 'FormBoton') and
    not Sin.Contains(BOTON + 'Click') and not string.Join(' ', D['eventsWithMethodNotPublished'].Textos).Contains(BOTON +
    'Click'), Copy(D.Txt, 1, 500));
  // I6 el eco de una tanda que se deshace
  var L := Copy(Base, 1, 1).ToUpper;
  var TXT := PRJ + '\notas.txt';
  Escribe(TXT, Format('R := ''[^\s:]'' + ''%s:\datos'';'#10'S := ''%s:\otro'';'#10, [L, L]));
  Antes := Crudo(TXT);
  R := Llama('delphi_textedit', ['path', TXT, 'edits',
    EnJson(Lista([Obj(['fragment', Format('%s:\datos', [L]), 'new', Format('%s:\DATOS', [L]), 'atline', 1]),
    Obj(['fragment', 'no-esta', 'new', 'x', 'atline', 2])]))]);
  Check('I6 tanda con una entrada mala: ROLLBACK y el fichero intacto', Abre(R, SR_PATCH_EDITS_ROLLED_FMT) and
    (Crudo(TXT) = Antes), Copy(R, 1, 400));
  Check('I6b la linea releida del disco viene TAL CUAL y en una linea suya (era "[^\srv0:]" y la letra virtual)',
    TRegEx.Match(R, Format('(?m)^\s+1\|R := ''\[\^\\s:\]'' \+ ''%s:\\DATOS'';', [L])).Success, Copy(R, 1, 600));
  Check('I6c la cita del disco de la entrada que fallo, tambien tal cual', R.Contains(Format('2|S := ''%s:\otro'';', [L])),
    Copy(R, 1, 800));
  Check('I6d lo que tecleo el agente (el fragmento, no la linea del disco) sale enmascarado',
    R.Contains('OK: ' + Virtual(Format('%s:\datos', [L])) + '  ->') and not R.Contains(Format('OK: %s:', [L])),
    Copy(R, 1, 600));
  // (revisor de baterias, 18-oct-2026) la GEMELA: el eco del deshacer de una tanda de delphi_edit (un .pas) no lo miraba nadie
  var Pasi6 := PRJ + '\UNotasI6.pas';
  Escribe(Pasi6, Format('unit UNotasI6;'#10'interface'#10'const R = ''[^\s:]'' + ''%s:\datos'';'#10'const S = ' +
      '''%s:\otro'';'#10'implementation'#10'end.'#10, [L, L]));
  Antes := Crudo(Pasi6);
  R := Llama('delphi_edit', ['path', Pasi6, 'edits',
    EnJson(Lista([Obj(['fragment', Format('%s:\datos', [L]), 'new', Format('%s:\DATOS', [L]), 'atline', 3]),
    Obj(['fragment', 'no-esta', 'new', 'x', 'atline', 4])]))]);
  Check('I6e delphi_edit: tanda con una entrada mala, ROLLBACK y el .pas intacto', Abre(R, SR_PATCH_EDITS_ROLLED_FMT) and
    (Crudo(Pasi6) = Antes), Copy(R, 1, 400));
  Check('I6f ...la linea releida del disco, TAL CUAL y en una linea suya',
    TRegEx.Match(R, Format('(?m)^\s+3\|const R = ''\[\^\\s:\]'' \+ ''%s:\\DATOS'';', [L])).Success, Copy(R, 1, 600));
  Check('I6g ...y lo que tecleo el agente, enmascarado', R.Contains('OK: ' + Virtual(Format('%s:\datos', [L])) + '  ->') and
    not R.Contains(Format('OK: %s:', [L])), Copy(R, 1, 600));
  // I7 la PUERTA rechaza los controles sin citar rutas ni raices una ruta con un salto y '1|' dentro hacia que el filtro de
  // las tools de eco tomara su segunda linea por una cita del disco: las raices del servidor salian con su letra real
  // (revision del 4-oct-2026; tambien en la 1.12.1)
  for var P in ['a'#10'1|', 'a'#10'b  ->  1|'] do
  begin
    R := Llama('delphi_read', ['path', P]);
    // (y en su forma LARGA: BASE viene corta, 8.3, del %TEMP%, y el servidor escribe la larga; revisor de baterias,
    // 18-oct-2026)
    Check(Format('I7 la negativa de la puerta con %s no cita ninguna raiz', [Repr(P)]), Rechazado(R) and
      Es(R, SR_GUARD_CONTROL_EN_RUTA_FMT) and not R.Contains(Virtual(Base)) and not R.Contains(Base) and
      not R.Contains(Virtual(Larga(Base))) and not R.Contains(Larga(Base)), Copy(R, 1, 400));
  end;
  // I8 la cabecera que ABRE una clase (PATRON_ABRE_CLASE) insert=metodo tomaba la primera 'TFoo = class': una declaracion
  // adelantada, y escribia la declaracion DENTRO de un metodo del implementation (medido el 4-oct-2026: E2070, y la tool decia
  // "las dos mitades")
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UAdelantada', 'project', DPR]);
  var Uade := PRJ + '\UAdelantada.pas';
  EscribeCrudo(Uade, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UAdelantada;

    interface

    type
      TFoo = class;
      TFooClass = class of TFoo;
      TBar = class
      public
        procedure B;
      end;
      TFoo = class
      public
        procedure F;
      end;

    implementation

    procedure TBar.B;
    begin
    end;

    procedure TFoo.F;
    begin
    end;

    end.

    ''')));
  R := Llama('delphi_edit', ['path', Uade, 'insert', 'metodo', 'inclass', 'TFoo', 'code',
    'procedure Nuevo;'#10'begin'#10'end;']);
  U := TalCual(Uade);
  var Clase := U.Substring(U.IndexOf('  TFoo = class'#13#10),
    U.IndexOf('implementation') - (U.IndexOf('  TFoo = class'#13#10)));
  Check('I8 insert=metodo con una declaracion adelantada: la declaracion va en la clase de verdad',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and Clase.Contains('procedure Nuevo;') and
    U.Contains('procedure TFoo.Nuevo;') and (Veces('procedure Nuevo;', U) = 1), Copy(R, 1, 300) + ' | ' + U);
  Ok := Construye(Srv, Dproj, Err);
  Check('I8b ...y el proyecto COMPILA', Ok, Err);
  // una clase SIN cuerpo no tiene donde poner el metodo: se dice (se escribia dentro de un metodo de la clase siguiente,
  // E2070; medido el 4-oct-2026) leido ANTES: open(..., 'w') trunca el fichero
  var TxtLeido := TalCual(Uade);
  EscribeCrudo(Uade, #$EF#$BB#$BF + AUtf8(StringReplace(TxtLeido, '  TBar = class'#13#10,
    '  EMio = class(TObject);'#13#10'  TBar = class'#13#10, [])));
  Antes := Crudo(Uade);
  R := Llama('delphi_edit', ['path', Uade, 'insert', 'metodo', 'inclass', 'EMio', 'code',
    'procedure Otro;'#10'begin'#10'end;']);
  Check('I8c insert=metodo en una clase sin cuerpo: rechazado y nada escrito', Rechazado(R) and
    Es(R, SR_EDIT_CLASE_SIN_CUERPO_FMT) and (Crudo(Uade) = Antes), Copy(R, 1, 300));
  // I9 un nombre que ACABA en un acento, junto a otro que lo contiene el '\b' viejo casaba dentro de Caf\u00e9x (la e
  // acentuada no es \w) y no en Caf\u00e9: el rename cambiaba el que no era
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UCafe', 'project', DPR]);
  var Ucafe := PRJ + '\UCafe.pas';
  EscribeCrudo(Ucafe, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UCafe;

    interface

    function %(c)s: Integer;
    function %(c)sx: Integer;
    function Ambos: Integer;

    implementation

    function %(c)s: Integer;
    begin
      Result := 1;
    end;

    function %(c)sx: Integer;
    begin
      Result := 2;
    end;

    function Ambos: Integer;
    begin
      Result := %(c)sx + %(c)s;
    end;

    end.

    '''.Replace('%(c)s', CAFE))));
  LasLineas := TalCual(Ucafe).Replace(#13#10, #10).Split([#10]);
  Li := IndexStr(Format('function %s: Integer;', [CAFE]), LasLineas);
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Ucafe, 'line', Li, 'character', 9, 'newname', 'Té', 'mode', 'apply']));
  U := TalCual(Ucafe);
  Check(Format('I9 rename de un nombre que acaba en acento: cambia el suyo y deja %sx', [CAFE]), J['applied'].Si and
    (Veces(CAFE + 'x', U) = 3) and U.Contains(Format('Result := %sx + Té;', [CAFE])) and U.Contains('function Té: Integer;'),
    Copy(J.Txt, 1, 300) + ' | ' + Cola(U, 300));
  Ok := Construye(Srv, Dproj, Err);
  Check('I9b ...y el proyecto COMPILA', Ok, Err);
  // I10 el nombre de una unit NUEVA: la regla entera (Lsp.Scaffold) createunit solo miraba que fuera un identificador:
  // Begin.pas pasaba (createunit salio de delphi_edit en la 1.28: la unit suelta de delphi_create, con la misma regla)
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'Begin', 'dir', PRJ]);
  Check('I10 una unit nueva que se llama como una palabra reservada: rechazada', Rechazado(R) and
    Es(R, SR_CREATE_RESERVED_FMT) and not Existe(PRJ + '\Begin.pas'), Copy(R, 1, 300));
  // I11 el resumen de una carpeta: lo de detras de una adelantada no es suyo
  var DIG := Base + '\Dig';
  CreaCarpeta(DIG);
  EscribeCrudo(DIG + '\UDig.pas', #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UDig;

    interface

    type
      TCosa = class;
      TProc = procedure of object;
      TCosa = class
      public
        procedure Hola;
      end;

    implementation

    procedure TCosa.Hola;
    begin
    end;

    end.

    ''')));
  D := TJson.De(Llama('delphi_symbols', ['path', DIG]));
  var Declarados := Obj([]);
  for var Suya in DeCadaGrupo(D, 'units') do
    for var X in Suya['declares'].Lista do
      Anade(Declarados, [X['decl'].Txt, X['of'].Txt]);
  var Decl := TJson.De(EnJson(Declarados));
  Check('I11 symbols de carpeta: un tipo detras de una adelantada no sale como de esa clase',
    Decl.Trae('TProc = procedure of object;') and (Decl['TProc = procedure of object;'].Txt = '') and (Decl['procedure Hola;'].Txt = 'TCosa'), Copy(Decl.Txt, 1, 400));
  // I12 lo que dcc lee como identificador: tambien el punto volado medido el 4-oct-2026: dcc compila Col\u00b7lecci\u00f3 (y
  // cualquier caracter no ASCII del plano basico); la regla \p{L} lo partia en dos
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UPunto', 'project', DPR]);
  var Upunto := PRJ + '\UPunto.pas';
  EscribeCrudo(Upunto, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UPunto;

    interface

    function Coleccion: Integer;
    function Usa: Integer;

    implementation

    function Coleccion: Integer;
    begin
      Result := 1;
    end;

    function Usa: Integer;
    begin
      Result := Coleccion + 1;
    end;

    end.

    ''')));
  LasLineas := TalCual(Upunto).Replace(#13#10, #10).Split([#10]);
  Li := IndexStr('function Coleccion: Integer;', LasLineas);
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Upunto, 'line', Li, 'character', 10, 'newname', COL, 'mode', 'apply']));
  U := TalCual(Upunto);
  Check('I12 rename a un nombre con el punto volado: aceptado y aplicado (dcc lo compila)', J['applied'].Si and
    (Veces(COL, U) = 3), Copy(J.Txt, 1, 300) + ' | ' + Cola(U, 200));
  Ok := Construye(Srv, Dproj, Err);
  Check('I12b ...y el proyecto COMPILA', Ok, Err);
  // (en su propio fichero: medido que, en el UPunto del rename, el check pasaba tambien con la regla vieja si el rename no
  // habia escrito el nombre)
  Escribe(PRJ + '\Punto.txt', Crlf(Format('x := %s;'#10, [COL])));
  J := TJson.De(Llama('delphi_search', ['root', PRJ, 'query', 'Col', 'wholeword', True, 'pattern', 'Punto.txt']));
  // el control en el MISMO fichero: la palabra entera si se encuentra (si la mascara no lo recorriera, total 0 pasaba igual;
  // revisor de baterias, 18-oct-2026)
  var J2 := TJson.De(Llama('delphi_search', ['root', PRJ, 'query', COL, 'wholeword', True, 'pattern', 'Punto.txt']));
  Check(Format('I12c search wholeword: "Col" no es una palabra entera dentro de %s (y %s entera si)', [COL, COL]),
    (J['total'].Num = 0) and (J2['total'].Num = 1), Dice([Copy(J.Txt, 1, 200), Copy(J2.Txt, 1, 200)]));
  Cierra(Srv);
  // su carpeta, con su copia del exe (revisor de baterias de la 1.27)
end;

initialization
  Apunta('identificadores', 'identificadores battery', TIdentificadores);

end.
