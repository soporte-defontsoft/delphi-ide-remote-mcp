unit LspTests.Pascal;

// El lector de directivas Pascal (DirectivasPascal) y el de las de fichero
// que usan la mudanza y la puerta del build: una directiva COMENTADA (con
// llaves, parentesis-asterisco o //) o dentro de una cadena no es una
// directiva; la forma parentesis-asterisco-dolar si (revision del
// 27-sep-2026, David: "incluso //").

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDirectivasTests = class
  public
    [Test] procedure SoloLasDeVerdad;
    [Test] procedure LasDeFicheroNoVenLasComentadas;
    [Test] procedure LlavesAnidadasSeVen;
    [Test] procedure LaDirectivaSinCerrarEntera;
    [Test] procedure LosTrozosDeUnaDeFichero;
    [Test] procedure ElGrupoDeClasesDelIde;
    [Test] procedure UnNombreNuevoNoEsPalabraReservada;
    [Test] procedure UnPaqueteLoEsPorSuCabecera;
    [Test] procedure LosCondicionalesPorSuNombre;
    [Test]
    procedure LasDeFicheroPorSuNombre;
  end;

  // EL lexico (Lsp.Pascal): que es codigo, cadena, comentario y directiva.
  // Censo del 2-oct-2026: una docena de lectores con su trozo de la regla, y
  // nueve fallos medidos en cuatro tools.
  [TestFixture]
  TLexicoTests = class
  public
    { R1 de la 1.38: el texto para el motor al que se le pregunta. Las comparaciones, como '>'; un
      generico, una cadena, un comentario y una directiva, ni tocarlos; la misma longitud siempre. }
    [Test] procedure ElMenorQueAlReves;
    [Test] procedure DosBarrasComentanHastaElFinalHayaLoQueHaya;
    [Test] procedure DentroDeUnaLlaveNoHayComentarioDeLinea;
    [Test] procedure UnaCadenaNoPasaDeSuLinea;
    [Test] procedure ElComentarioDeLineaDetrasDeUnaCadenaConBarras;
    [Test] procedure LaCadenaDeVariasLineas;
    [Test] procedure ElEstadoViajaEntreLineas;
    [Test] procedure LaVistaConservaLargoYSaltos;
    [Test] procedure CadaClaseEnSuSitio;
    [Test] procedure LaLineaAcabaDondeCierraSuComentario;
  end;

  // EL identificador (Lsp.Pascal): una letra de cualquier alfabeto. El TRegEx
  // del RTL no la ve con \w ni con \b (medido el 4-oct-2026), y una sesentena
  // de regex del servidor la escribian asi.
  [TestFixture]
  TIdentificadorTests = class
  public
    [Test] procedure UnaLetraDeCualquierAlfabeto;
    [Test] procedure LoQueAceptaDcc;
    [Test] procedure LaPalabraEnteraConAcentos;
    [Test] procedure ElCaracterYElPatronDicenLoMismo;
    [Test] procedure ElMismoIdentificadorTambienConAcentos;
    [Test] procedure ElUltimoTrozoYLasReservadas;
    [Test] procedure LasPalabrasDeUnaRutina;
    [Test] procedure LaClaveNoLlevaElIdiomaDelUsuario;
    [Test] procedure ElPliegueNoLlevaElIdiomaDelUsuario;
    [Test]
    procedure LaPalabraDelNombre;
    // RENAME-051 (1.33): una cadena que ES un nombre de codigo se pone para mirar
    // en un rename; la prosa que lo nombra, no (delphi_report de un proyecto FMX, 9-dic-2026)
    [Test] procedure UnaCadenaQueNombraFrenteALaProsa;
    [Test] procedure LaCadenaDeUnaColumnaComoLaLeeDcc;
  end;

  // LA cabecera y LOS end. de un fuente (Lsp.Pascal): eran cinco lectores de
  // la cabecera y siete del end. (inventario del 10-oct-2026), y no tenian
  // prueba propia (B6 del revisor de la cabecera y el end).
  [TestFixture]
  TCabeceraYEndTests = class
  public
    [Test] procedure LaCabeceraComoLaLeeDcc;
    [Test] procedure LoQueNoEsUnNombreTalCual;
    [Test] procedure SinCabeceraOSinCerrar;
    [Test] procedure LosEndConPuntoComoLosLeeDcc;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Lsp.Pascal,
  Lsp.ProjectUnits,
  System.RegularExpressions,
  Lsp.Discovery;

procedure TDirectivasTests.SoloLasDeVerdad;
var
  D: TArray<TDirectivaPascal>;
begin
  D := DirectivasPascal(
    '// {$I comentada.inc}'#13#10 +
    '{ en un comentario: {$I tampoco.inc} }'#13#10 +
    'S := ''{$I en una cadena}'';'#13#10 +
    '{$IFDEF MSWINDOWS}'#13#10 +
    '(*$I parentesis.inc*)'#13#10 +
    '{$ENDIF}');
  Assert.IsTrue(Length(D) = 3, 'directivas: ' + IntToStr(Length(D)));
  Assert.AreEqual('IFDEF', D[0].Nombre);
  Assert.AreEqual('MSWINDOWS', D[0].Argumento.Trim);
  Assert.AreEqual('I', D[1].Nombre);
  Assert.AreEqual('parentesis.inc', D[1].Argumento.Trim);
  Assert.AreEqual('ENDIF', D[2].Nombre);
end;

// LA gramatica de los condicionales (CondicionalDe, forma 4 de la 1.26): cada
// nombre en su clase, y el nombre llega en mayusculas aunque el fuente lo
// escriba en minusculas (los lectores de un uses lo comparaban con MatchText)
procedure TDirectivasTests.LosCondicionalesPorSuNombre;
var
  D: TArray<TDirectivaPascal>;
begin
  for var N in ['IF', 'IFDEF', 'IFNDEF', 'IFOPT'] do
    Assert.IsTrue(CondicionalDe(N) = cdAbre, N);
  Assert.IsTrue(CondicionalDe('ELSEIF') = cdRama, 'ELSEIF');
  Assert.IsTrue(CondicionalDe('ELSE') = cdSiNo, 'ELSE');
  for var N in ['ENDIF', 'IFEND'] do
    Assert.IsTrue(CondicionalDe(N) = cdCierra, N);
  for var N in ['DEFINE', 'UNDEF', 'I', 'INCLUDE', 'IFDEFX', 'ELSES', ''] do
    Assert.IsTrue(CondicionalDe(N) = cdNinguno, N);
  D := DirectivasPascal('{$ifdef X} A (*$Else*) B {$IfEnd}');
  Assert.IsTrue(Length(D) = 3, 'directivas: ' + IntToStr(Length(D)));
  Assert.IsTrue(CondicionalDe(D[0].Nombre) = cdAbre, D[0].Nombre);
  Assert.IsTrue(CondicionalDe(D[1].Nombre) = cdSiNo, D[1].Nombre);
  Assert.IsTrue(CondicionalDe(D[2].Nombre) = cdCierra, D[2].Nombre);
end;

procedure TDirectivasTests.LasDeFicheroNoVenLasComentadas;
const
  T = '// {$I ..\viejo.inc}'#13#10 + '(*$I ..\b.inc*)'#13#10 + '{$R ..\a.res ..\a.rc}';
var
  F: TArray<TDirectivaFichero>;
begin
  F := DirectivasDeFichero(T);
  Assert.IsTrue(Length(F) = 3, 'rutas: ' + IntToStr(Length(F)));
  Assert.AreEqual('..\b.inc', F[0].Ruta);
  Assert.AreEqual('..\b.inc', Copy(T, F[0].Inicio, F[0].Largo), 'la posicion');
  Assert.AreEqual('..\a.res', F[1].Ruta);
  Assert.AreEqual('..\a.rc', F[2].Ruta);
  Assert.AreEqual('..\a.rc', Copy(T, F[2].Inicio, F[2].Largo), 'la segunda ruta de R');
end;

procedure TDirectivasTests.LlavesAnidadasSeVen;
var
  L, Fines: TArray<Integer>;
begin
  // la trampa: un comentario de llave que cita una directiva de llave-dolar
  L := LlavesAnidadas('x := 1;'#10'{ cita {$IFDEF X} aqui }'#10'y := 2;', Fines);
  Assert.IsTrue((Length(L) = 1) and (L[0] = 2), 'la linea 2');
  Assert.IsTrue((Length(Fines) = 1) and (Fines[0] = 2), 'lo cierra la primera llave, en la 2');
  // abierto en una linea y con la llave en OTRA: empieza en la 1 y lo cierra la
  // llave del {$I} de la 2 (lo que AvisosDeLlaves cruza con lo escrito)
  L := LlavesAnidadas('{ uno'#13#10'  la ruta de un {$I x.inc} dos'#13#10'  tres }', Fines);
  Assert.IsTrue((Length(L) = 1) and (L[0] = 1) and (Fines[0] = 2), 'de la 1 a la 2');
  // y lo que no lo es: //, parentesis-asterisco, una cadena, un comentario normal
  L := LlavesAnidadas('// {$IFDEF X}'#10'(* { dentro *)'#10'S := ''{ {'';'#10'{ normal }', Fines);
  Assert.IsTrue(Length(L) = 0, 'nada: ' + IntToStr(Length(L)));
  // con los saltos en CR sueltos, la misma linea (contaba solo los LF;
  // revision de la 1.10.0)
  L := LlavesAnidadas('x := 1;'#13'{ cita {$IFDEF X} aqui }'#13'y := 2;', Fines);
  Assert.IsTrue((Length(L) = 1) and (L[0] = 2), 'la linea 2, en CR');
end;

procedure TDirectivasTests.LaDirectivaSinCerrarEntera;
var
  D: TArray<TDirectivaPascal>;
begin
  // sin cerrar, hasta el final: la de parentesis-asterisco perdia su ultimo
  // caracter (revision de la 1.10.0)
  D := DirectivasPascal('(*$IFDEF DEBUG');
  Assert.AreEqual('DEBUG', D[0].Argumento.Trim, 'parentesis-asterisco');
  D := DirectivasPascal('{$IFDEF DEBUG');
  Assert.AreEqual('DEBUG', D[0].Argumento.Trim, 'llave');
  D := DirectivasPascal('(*$IFDEF DEBUG*)');
  Assert.AreEqual('DEBUG', D[0].Argumento.Trim, 'cerrada');
end;

function Lineas(const AComentarios: TArray<Integer>): string;
begin
  Result := '';
  for var C in AComentarios do
    Result := Result + IntToStr(C) + ' ';
  Result := Result.Trim;
end;

procedure TLexicoTests.DosBarrasComentanHastaElFinalHayaLoQueHaya;
begin
  // ni la llave, ni la comilla, ni la directiva, ni la coma de detras cuentan
  Assert.AreEqual('4 0', Lineas(ComentariosDeLinea(['A; // {$IFDEF X} it''s } ,', 'B;'])));
  Assert.AreEqual('A;' + StringOfChar(' ', 23) + #10'B;',
    VistaPascal('A; // {$IFDEF X} it''s } ,'#10'B;', [cpCodigo]), 'la segunda linea es codigo');
end;

procedure TLexicoTests.DentroDeUnaLlaveNoHayComentarioDeLinea;
begin
  // el caso de adduses (SYS-006): el // de https:// esta dentro de la llave
  Assert.AreEqual('0', Lineas(ComentariosDeLinea(['UA {ver https://docwiki}'])));
  Assert.AreEqual('0', Lineas(ComentariosDeLinea(['UA (* https://x *)'])));
end;

procedure TLexicoTests.UnaCadenaNoPasaDeSuLinea;
begin
  // una cadena sin cerrar acaba en su linea, como para el compilador: la
  // siguiente es codigo, y su // es un comentario
  Assert.AreEqual('0 4', Lineas(ComentariosDeLinea(['S := ''abc', 'X; // c'])));
end;

procedure TLexicoTests.ElComentarioDeLineaDetrasDeUnaCadenaConBarras;
begin
  // el caso de INSERT (EDIT-071): el // de 'http://x' es de la cadena
  Assert.AreEqual('0', Lineas(ComentariosDeLinea(
    ['procedure Abre(const U: string = ''http://x'');'])));
  Assert.AreEqual('17', Lineas(ComentariosDeLinea(['S := ''a//b''; X; // c'])));
end;

procedure TLexicoTests.LaCadenaDeVariasLineas;
begin
  // tres comillas solas al final de una linea: lo de dentro es cadena,
  // tambien lo que empieza por //, hasta la linea que empieza por tres
  Assert.AreEqual('0 0 0 1', Lineas(ComentariosDeLinea(
    ['S := ''''''', '  // no es un comentario', '  '''''';', '// este si'])));
  // y tres comillas que no van solas son una cadena de una linea
  Assert.AreEqual('15', Lineas(ComentariosDeLinea(['S := ''''''a''''''; // c'])));
  // ni con un blanco detras: dcc dice E2052 (cadena sin cerrar) y la linea
  // siguiente es codigo para el (medido en la revision de la 1.10.0)
  Assert.AreEqual('0 3', Lineas(ComentariosDeLinea(['S := '''''' ', '  // si es un comentario'])));
end;

procedure TLexicoTests.ElEstadoViajaEntreLineas;
begin
  // un // dentro de una llave que viene de antes no es un comentario de
  // linea, y la llave cierra en la primera }
  Assert.AreEqual('0 0 0 4', Lineas(ComentariosDeLinea(
    ['{ abre', '// dentro de la llave', '}', 'X; // si'])));
end;

procedure TLexicoTests.LaVistaConservaLargoYSaltos;
const
  T = 'unit U;'#13#10'{ lo de antes:'#13#10'end.'#13#10'}'#13#10'S := ''end.'';'#13#10'end.';
var
  V: string;
begin
  V := VistaPascal(T, [cpCodigo]);
  Assert.AreEqual(Length(T), Length(V), 'el largo');
  for var I := 1 to Length(T) do
    if CharInSet(T[I], [#10, #13]) then
      Assert.AreEqual(string(T[I]), string(V[I]), 'el salto en ' + IntToStr(I));
  // el caso de INSERT (EDIT-049): el end. comentado y el de la cadena no
  // estan en la vista del codigo; el de verdad si
  Assert.AreEqual(1, Integer(V.CountChar('.')), 'un solo end. de codigo: ' + V);
  Assert.IsTrue(V.EndsWith('end.'), 'el ultimo');
end;

procedure TLexicoTests.CadaClaseEnSuSitio;
const
  T = 'A {x} (*y*) {$IFDEF Z} (*$I w*) ''s'' // c';
var
  C: TArray<TClasePascal>;
begin
  C := ClasesPascal(T);
  Assert.IsTrue(C[1] = cpCodigo, 'A');
  Assert.IsTrue(C[Pos('{x}', T)] = cpComentario, 'la llave');
  Assert.IsTrue(C[Pos('(*y', T)] = cpComentario, 'parentesis-asterisco');
  Assert.IsTrue(C[Pos('{$IFDEF', T)] = cpDirectiva, 'llave-dolar');
  Assert.IsTrue(C[Pos('(*$I', T)] = cpDirectiva, 'parentesis-asterisco-dolar');
  Assert.IsTrue(C[Pos('''s''', T)] = cpCadena, 'la cadena');
  Assert.IsTrue(C[Pos('// c', T)] = cpLinea, 'la de //');
  Assert.IsTrue(C[Length(T)] = cpLinea, 'hasta el final');
end;

procedure TLexicoTests.LaLineaAcabaDondeCierraSuComentario;
begin
  // lo que se escribe detras de una linea va detras de donde ACABA: un INSERT
  // en un .dpr y un uses creado caian dentro del comentario abierto en ella
  // (revision de la 1.10.0, medido)
  Assert.AreEqual(1, LineaQueCierra(['uses A; { las units', '  de arriba }', 'begin'], 0), 'la llave');
  Assert.AreEqual(0, LineaQueCierra(['A;', 'B'], 0), 'sin comentario');
  Assert.AreEqual(0, LineaQueCierra(['A; // {', 'B'], 0), 'un // acaba en su linea');
  Assert.AreEqual(2, LineaQueCierra(['S := ''''''', 'x', '  '''''';', 'y'], 0), 'una cadena de varias lineas');
  Assert.AreEqual(17, FinDeLinea('interface { x'#13#10'}'#13#10'impl', 1), 'en el texto: el CR de detras del cierre');
  Assert.AreEqual(5, FinDeLinea('uses', 1), 'sin salto: el final');
end;

procedure TIdentificadorTests.UnaCadenaQueNombraFrenteALaProsa;
begin
  // lo que el codigo busca por nombre al ejecutar: bloquea
  Assert.IsTrue(CadenaQueNombra('ShowPantalla', 'ShowPantalla'), 'el nombre solo (FindComponent)');
  Assert.IsTrue(CadenaQueNombra('showpantalla', 'ShowPantalla'), 'sin distinguir mayusculas, como Pascal');
  Assert.IsTrue(CadenaQueNombra(' TFicha ', 'TFicha'), 'con blancos alrededor');
  Assert.IsTrue(CadenaQueNombra('UPantallas.TFicha', 'TFicha'), 'cualificado (FindType)');
  Assert.IsTrue(CadenaQueNombra('UPantallas.TFicha', 'UPantallas'), 'el tramo de la unidad');
  Assert.IsTrue(CadenaQueNombra('ShowPantalla;HidePantalla', 'HidePantalla'), 'lista con ;');
  Assert.IsTrue(CadenaQueNombra('A, ShowPantalla | B', 'ShowPantalla'), 'lista con , y |');
  Assert.IsTrue(CadenaQueNombra('Owner.ShowPantalla()', 'ShowPantalla'), 'expresion con ()');
  Assert.IsTrue(CadenaQueNombra('Acción', 'Acción'), 'con acento, como dcc');
  Assert.IsTrue(CadenaQueNombra('A;ShowPantalla;', 'ShowPantalla'), 'separador al final');
  // prosa: no bloquea
  Assert.IsFalse(CadenaQueNombra('ShowPantalla: %s no tiene ventana', 'ShowPantalla'), 'el mensaje del informe');
  Assert.IsFalse(CadenaQueNombra('llama a ShowPantalla', 'ShowPantalla'), 'palabras con espacios');
  Assert.IsFalse(CadenaQueNombra('ShowPantalla(1)', 'ShowPantalla'), 'con argumentos');
  Assert.IsFalse(CadenaQueNombra('ShowPantalla, luego cierra', 'ShowPantalla'), 'lista con prosa');
  // nombres, pero no ese
  Assert.IsFalse(CadenaQueNombra('ShowPantallas', 'ShowPantalla'), 'otro nombre (mas largo)');
  Assert.IsFalse(CadenaQueNombra('HidePantalla', 'ShowPantalla'), 'otro nombre');
  Assert.IsFalse(CadenaQueNombra('', 'ShowPantalla'), 'vacia');
end;

procedure TIdentificadorTests.LaCadenaDeUnaColumnaComoLaLeeDcc;
begin
  //                            1234567890123456789012345678
  Assert.AreEqual('ShowPantalla', CadenaDeLaColumna('  X := FindComponent(''ShowPantalla'');', 25), 'la cadena de esa columna');
  Assert.AreEqual('it''s Foo', CadenaDeLaColumna('S := ''it''''s Foo'';', 12), 'las dobles deshechas');
  Assert.AreEqual('b', CadenaDeLaColumna('''a'' + ''b''', 8), 'la segunda de dos');
  Assert.AreEqual('', CadenaDeLaColumna('X := Foo; // ''Foo''', 7), 'en el codigo: ninguna');
  Assert.AreEqual('', CadenaDeLaColumna('X := Foo; // ''Foo''', 16), 'en un comentario: ninguna');
  Assert.AreEqual('', CadenaDeLaColumna('abc', 10), 'fuera de la linea');
end;

procedure TIdentificadorTests.UnaLetraDeCualquierAlfabeto;
begin
  Assert.IsTrue(EsIdentificador('AñadirLineaTexto'), 'AñadirLineaTexto');
  Assert.IsTrue(EsIdentificador('lblDirección'), 'lblDirección');
  Assert.IsTrue(EsIdentificador('Último'), 'Último');
  Assert.IsTrue(EsIdentificador('_x1'), '_x1');
  Assert.IsFalse(EsIdentificador('1x'), '1x');
  Assert.IsFalse(EsIdentificador(''), 'vacio');
  Assert.IsFalse(EsIdentificador('a b'), 'a b');
  // el $ de PCRE casa delante de un salto final: con su salto no lo es
  Assert.IsFalse(EsIdentificador('Foo'#10), 'con salto');
  Assert.IsFalse(EsIdentificador('Vcl.Forms'), 'puntos sin APuntos');
  Assert.IsTrue(EsIdentificador('Vcl.Forms', True), 'Vcl.Forms');
  Assert.IsTrue(EsIdentificador('Modulo.Año', True), 'Modulo.Año');
  Assert.IsFalse(EsIdentificador('Vcl..Forms', True), 'dos puntos');
  Assert.IsFalse(EsIdentificador('Vcl.', True), 'punto final');
end;

{ Lo que dcc compila como identificador y lo que no (medido el 4-oct-2026,
  una funcion con cada clase de caracter): cualquier caracter no ASCII del
  plano basico, tambien al principio; fuera del plano basico, E2038 }
procedure TIdentificadorTests.LoQueAceptaDcc;
begin
  Assert.IsTrue(EsIdentificador('Col·lecció'), 'el punto volado catalan');
  Assert.IsTrue(EsIdentificador('·Punto'), 'tambien al principio');
  Assert.IsTrue(EsIdentificador('Cafe' + #$0301), 'una marca combinante');
  Assert.IsTrue(EsIdentificador('Siglo' + #$216B), 'un numeral romano');
  Assert.IsTrue(EsIdentificador('Precio€') and EsIdentificador('€Precio'), 'el euro');
  Assert.IsTrue(EsIdentificador('Uno' + #$00A0 + 'Dos'), 'un espacio duro');
  Assert.IsFalse(EsIdentificador('Equis' + #$D835#$DC65), 'una letra fuera del plano basico');
  Assert.IsFalse(EsIdentificador('Uno Dos') or EsIdentificador('Uno-Dos'), 'el espacio y el guion ASCII no');
  Assert.AreEqual(1, TRegEx.Matches('x := Col·lecció + 1;', PatronIdentEntero('Col·lecció')).Count,
    'el patron lo lee entero');
  Assert.AreEqual(0, TRegEx.Matches('x := Col·lecció;', PatronIdentEntero('Col')).Count,
    'y Col no es una palabra entera dentro');
end;

procedure TIdentificadorTests.LaPalabraEnteraConAcentos;
const
  T = 'x := Añoñ + Año;';
begin
  // Pascal no distingue mayusculas, tampoco en la Ñ; ni AñoStr ni fAño son Año
  Assert.AreEqual(2, TRegEx.Matches('Año := AñoStr + fAño + AÑO;',
    '(?i)' + PatronIdentEntero('año')).Count, 'Año');
  // con un acento al principio, '\b' no casaba nunca
  Assert.AreEqual(1, TRegEx.Matches(' Último ', PatronIdentEntero('Último')).Count, 'al principio');
  Assert.AreEqual(0, TRegEx.Matches('PenÚltimo', PatronIdentEntero('Último')).Count, 'dentro de otro');
  // y con uno al final, '\b' casaba dentro de otro nombre (Caféx) y no en
  // Café: tambien contaba uno, el equivocado. La posicion lo dice (revision)
  Assert.AreEqual(1, TRegEx.Matches('Caféx := Café;', PatronIdentEntero('Café')).Count, 'al final');
  Assert.AreEqual(Pos('Café;', 'Caféx := Café;'),
    TRegEx.Match('Caféx := Café;', PatronIdentEntero('Café')).Index, 'al final, en su sitio');
  // la posicion es la del texto (la del rename): detras de una ñ, la suya
  Assert.AreEqual(Pos('Año;', T), TRegEx.Match(T, PatronIdentEntero('Año')).Index, 'la posicion');
end;

procedure TIdentificadorTests.ElCaracterYElPatronDicenLoMismo;
const
  MUESTRA = 'aZ_09ñÑáÜçßªº²µ·€-. ' + #$0301 + 'ЖλΣ中' + #$0663 + #$2163 + #9;
begin
  // los que recorren un texto y los que lo buscan con un patron: una regla
  for var C in MUESTRA do
  begin
    Assert.IsTrue(TRegEx.IsMatch(C, '\A' + PATRON_CAR_IDENT + '\z') = EsCaracterDeIdent(C),
      Format('de dentro: U+%.4x', [Ord(C)]));
    Assert.IsTrue(TRegEx.IsMatch(C, '\A' + PATRON_LETRA_IDENT + '\z') = EsLetraDeIdent(C),
      Format('el primero: U+%.4x', [Ord(C)]));
  end;
  // y el nombre entero: EsIdentificador recorre caracter a caracter lo que dicen
  // PATRON_IDENT y PATRON_IDENT_PUNTOS (antes ERA el patron: compilaba en cada llamada)
  var Nombres: TArray<string> := ['', 'a', '_', '1', 'a1', 'Año', 'Vcl.Forms', 'Vcl..Forms', 'Vcl.',
    '.Vcl', 'A.1', 'Foo'#10, 'a b', 'Uno-Dos', 'Equis' + #$D835#$DC65, 'Col·lecció.Año', '€.€'];
  for var S in Nombres do
  begin
    Assert.IsTrue(TRegEx.IsMatch(S, '\A' + PATRON_IDENT + '\z') = EsIdentificador(S, False),
      'sin puntos: "' + S + '"');
    Assert.IsTrue(TRegEx.IsMatch(S, '\A' + PATRON_IDENT_PUNTOS + '\z') = EsIdentificador(S, True),
      'con puntos: "' + S + '"');
  end;
end;

procedure TIdentificadorTests.ElMismoIdentificadorTambienConAcentos;
begin
  // dcc pliega tambien la caja de una letra acentuada (medido el 4-oct-2026:
  // 'uses UáRBOL' compila contra 'unit UÁrbol'); SameText solo A-Z
  Assert.IsTrue(MismoIdentificador('UÁrbol', 'uáRBOL'), 'UÁrbol');
  Assert.IsTrue(MismoIdentificador('Tamaño', 'TAMAÑO'), 'Tamaño');
  Assert.IsFalse(MismoIdentificador('Tamaño', 'Tamano'), 'sin la enye es otro');
  Assert.IsFalse(MismoIdentificador('Año', 'Años'), 'otro largo');
  Assert.AreEqual(ClaveDeIdentificador('año'), ClaveDeIdentificador('AÑO'), 'la clave');
  // ...y en una lista, donde: el orden de los hermanos de un form lo buscaba
  // con SameText (B-C4 de la 1.29; dcc da E2004 con Ñandu y ñandu, medido)
  Assert.AreEqual(1, IndiceDeIdentificador('ÁRBOL', ['x', 'árbol', 'Árbol']), 'el primero, por la caja de la acentuada');
  Assert.AreEqual(-1, IndiceDeIdentificador('Arbol', ['árbol']), 'sin el acento es otro');
  Assert.IsTrue(IdentificadorEnLista('ÑANDU1', ['Ñandu1']), 'esta');
end;

procedure TIdentificadorTests.ElUltimoTrozoYLasReservadas;
begin
  Assert.AreEqual('TForm', UltimoTrozo('Vcl.Forms.TForm'));
  Assert.AreEqual('TForm', UltimoTrozo('TForm'));
  Assert.IsTrue(EsPalabraReservada('Begin'), 'Begin');
  Assert.IsTrue(EsPalabraReservada('string'), 'string');
  Assert.IsFalse(EsPalabraReservada('Beginning'), 'Beginning');
end;

procedure TIdentificadorTests.LasPalabrasDeUnaRutina;
begin
  for var S in ['procedure X;', 'function X: Integer;', 'constructor Create;',
                'destructor Destroy;', 'operator Add(A, B: T): T;'] do
    Assert.IsTrue(TRegEx.IsMatch(S, '(?i)^' + PatronPalabraDeRutina + '\s'), S);
  Assert.IsFalse(TRegEx.IsMatch('property X;', '(?i)^' + PatronPalabraDeRutina + '\s'), 'property no');
  // una sola lista de directivas, con las nuevas (insert=metodo no conocia estas)
  Assert.IsTrue(MatchText('noreturn', DIRECTIVAS_DE_RUTINA) and MatchText('unsafe', DIRECTIVAS_DE_RUTINA));
  Assert.IsTrue(MatchText('overload', DIRECTIVAS_DE_RUTINA) and MatchText('message', DIRECTIVAS_DE_RUTINA));
end;

procedure TDirectivasTests.LosTrozosDeUnaDeFichero;
begin
  // vacio: ninguno ({$R} a secas; un Split()[0] leia fuera del array)
  Assert.IsTrue(Length(TrozosDeDirectiva('', 2)) = 0, 'vacio');
  Assert.IsTrue(Length(TrozosDeDirectiva('   ', 2)) = 0, 'solo blancos');
  // la vista FMX: el comodin y la plataforma, y el maximo manda
  var T := TrozosDeDirectiva(' *.iPad.fmx IOS', 1);
  Assert.IsTrue(Length(T) = 1, 'uno: ' + IntToStr(Length(T)));
  Assert.AreEqual('*.iPad.fmx', T[0].Texto);
  Assert.AreEqual(2, T[0].Inicio, 'donde empieza');
  Assert.IsTrue(T[0].Comilla = #0, 'sin comilla');
  // entre comillas, con un blanco dentro; y la segunda ruta
  T := TrozosDeDirectiva('''a b.res'' x.rc', 2);
  Assert.IsTrue(Length(T) = 2, 'dos: ' + IntToStr(Length(T)));
  Assert.AreEqual('a b.res', T[0].Texto);
  Assert.IsTrue(T[0].Comilla = '''', 'la comilla');
  Assert.AreEqual(2, T[0].Inicio, 'detras de la comilla');
  Assert.AreEqual('x.rc', T[1].Texto);
  Assert.AreEqual(11, T[1].Inicio, 'la segunda');
end;

{ Un nombre NUEVO (un form, un componente): un identificador que no es palabra
  reservada; formname=Begin pasaba (A23 de la 1.23). }
procedure TDirectivasTests.UnNombreNuevoNoEsPalabraReservada;
begin
  Assert.IsTrue(EsNombreNuevo('FormPrincipal'));
  Assert.IsTrue(EsNombreNuevo('Bot'#243'n'), 'un acento es de un identificador');
  Assert.IsFalse(EsNombreNuevo('Begin'), 'una palabra reservada, con cualquier mayuscula');
  Assert.IsFalse(EsNombreNuevo('2Form'), 'no empieza por un digito');
  Assert.IsFalse(EsNombreNuevo('A.B'), 'un nombre de form no lleva puntos');
  // lo que mide dcc (8-nov-2026, 'var <palabra>: Integer;'): string y object no
  // son nombres; out si (es una directiva, como operator u override)
  Assert.IsFalse(EsNombreNuevo('String'), 'string es reservada');
  Assert.IsFalse(EsNombreNuevo('object'), 'object es reservada');
  Assert.IsTrue(EsNombreNuevo('Out'), 'out compila como nombre: no es reservada');
  Assert.IsTrue(EsNombreNuevo('Operator'), 'operator tampoco');
end;

{ Un paquete por su CABECERA, como lo compila dcc (A30 de la 1.23): un .dpr
  que empieza por package da un .bpl. Un comentario delante no es cabecera. }
procedure TDirectivasTests.UnPaqueteLoEsPorSuCabecera;
begin
  Assert.IsTrue(EsFuenteDePaquete('package P;'#13#10'requires rtl;'#13#10'end.'));
  Assert.IsTrue(EsFuenteDePaquete('{ comentario }'#13#10'Package P;'#13#10'end.'), 'con cualquier mayuscula y un comentario delante');
  Assert.IsFalse(EsFuenteDePaquete('program P;'#13#10'begin'#13#10'end.'));
  Assert.IsFalse(EsFuenteDePaquete('// package Viejo;'#13#10'program P;'#13#10'begin'#13#10'end.'), 'un package comentado no cuenta');
  Assert.IsFalse(EsFuenteDePaquete('unit U;'#13#10'interface'#13#10'implementation'#13#10'end.'));
  // ...y un programa por la suya (F1-3 de la 1.29: delphi_test lo decidia por la extension)
  Assert.IsTrue(EsFuenteDePrograma('{ un test }'#13#10'Program T;'#13#10'begin'#13#10'end.'));
  Assert.IsFalse(EsFuenteDePrograma('package P;'#13#10'requires rtl;'#13#10'end.'), 'un .dpr que empieza por package no es un programa');
  Assert.IsFalse(EsFuenteDePrograma('library L;'#13#10'begin'#13#10'end.'), 'ni una biblioteca');
  Assert.IsFalse(EsFuenteDePrograma('// program Viejo;'#13#10'package P;'#13#10'end.'), 'un program comentado no cuenta');
end;

procedure TDirectivasTests.ElGrupoDeClasesDelIde;
begin
  // el que escribe el IDE en un modulo de datos, y su compositor: el inverso
  Assert.AreEqual('FMX.Controls.TControl', GrupoDeClasesDe('implementation'#13#10#13#10 +
    PseudoDirectivaGrupoDeClases('FMX.Controls.TControl') + #13#10#13#10'{$R *.dfm}'));
  Assert.AreEqual('Vcl.Controls.TControl', GrupoDeClasesDe('{%CLASSGROUP ''Vcl.Controls.TControl''}'));
  // comentada, en una cadena o sin ella: ninguno
  Assert.AreEqual('', GrupoDeClasesDe('// {%CLASSGROUP ''FMX.Controls.TControl''}'), 'comentada');
  Assert.AreEqual('', GrupoDeClasesDe('S := ''{%CLASSGROUP X}'';'), 'en una cadena');
  Assert.AreEqual('', GrupoDeClasesDe('{$R *.dfm}'), 'sin ella');
  // una marca del IDE no es una directiva del compilador
  Assert.IsTrue(Length(DirectivasPascal('{%CLASSGROUP ''X''}')) = 0, 'con $ no se lee');
end;

{ La cabecera como la lee dcc: la palabra en minusculas, el nombre con sus
  puntos y sin blancos ('unit A . B;' compila y es A.B) y sus posiciones en el
  texto: Ini en la palabra, NombreIni y NombreLen en lo ESCRITO, Fin detras
  del punto y coma. }
procedure TCabeceraYEndTests.LaCabeceraComoLaLeeDcc;
const
  T = '{ cabecera }'#13#10'Unit Vcl.Forms;'#13#10'interface';
var
  C: TCabeceraFuente;
begin
  Assert.IsTrue(CabeceraDeFuente(CodigoPascal(T), C));
  Assert.AreEqual('unit', C.Palabra, 'la palabra, en minusculas');
  Assert.AreEqual('Vcl.Forms', C.Nombre);
  Assert.AreEqual(Pos('Unit', T), C.Ini, 'la palabra, detras del comentario');
  Assert.AreEqual(Pos('Vcl.Forms', T), C.NombreIni, 'donde empieza el nombre');
  Assert.AreEqual(Length('Vcl.Forms'), C.NombreLen);
  Assert.AreEqual(Pos(';', T) + 1, C.Fin, 'detras de su punto y coma');
  // los blancos de alrededor de un punto no son del nombre; lo escrito si
  Assert.IsTrue(CabeceraDeFuente('unit A . B;', C));
  Assert.AreEqual('A.B', C.Nombre);
  Assert.AreEqual(Length('A . B'), C.NombreLen, 'lo escrito, con sus blancos');
  // ni el parentesis de un program ni una directiva de detras (B4 del revisor)
  Assert.IsTrue(CabeceraDeFuente('program P(Input, Output);', C));
  Assert.AreEqual('program', C.Palabra);
  Assert.AreEqual('P', C.Nombre);
  Assert.IsTrue(CabeceraDeFuente('unit U platform;', C));
  Assert.AreEqual('U', C.Nombre);
  Assert.IsTrue(CabeceraDeFuente('library Modulo.Año;', C), 'un nombre con acentos');
  Assert.AreEqual('Modulo.Año', C.Nombre);
  Assert.IsTrue(CabeceraDeFuente('package P;', C));
  Assert.AreEqual('package', C.Palabra);
end;

{ Lo escrito que no es un nombre, entero hasta el primer blanco: quien lo usa
  dice por que no vale (cortado en el guion, 'U-Mal' era 'U' y add-unit daba
  otra causa, CFG-038). }
procedure TCabeceraYEndTests.LoQueNoEsUnNombreTalCual;
var
  C: TCabeceraFuente;
begin
  Assert.IsTrue(CabeceraDeFuente('unit U-Mal;', C));
  Assert.AreEqual('U-Mal', C.Nombre);
  Assert.IsTrue(CabeceraDeFuente('unit 1U;', C));
  Assert.AreEqual('1U', C.Nombre, 'con un digito delante');
end;

procedure TCabeceraYEndTests.SinCabeceraOSinCerrar;
var
  C: TCabeceraFuente;
begin
  Assert.IsFalse(CabeceraDeFuente('', C), 'vacio');
  Assert.IsFalse(CabeceraDeFuente('interface'#13#10'end.', C), 'sin cabecera');
  Assert.IsFalse(CabeceraDeFuente('unit U', C), 'sin su punto y coma');
  Assert.IsFalse(CabeceraDeFuente(CodigoPascal('// unit Vieja;'#13#10'begin'), C), 'comentada');
  Assert.IsFalse(CabeceraDeFuente('units U;', C), 'otra palabra');
end;

{ Los end. como los lee dcc: la palabra, blancos (tambien saltos) y el punto,
  en orden; no un &end ni un end dentro de otro nombre, y en la vista del
  codigo ni el de un comentario ni el de una cadena. }
procedure TCabeceraYEndTests.LosEndConPuntoComoLosLeeDcc;
const
  T = 'program P; begin end.';
  DOS = '{$IFDEF X}'#13#10'end.'#13#10'{$ELSE}'#13#10'end'#13#10'  .'#13#10'{$ENDIF}';
var
  E: TArray<TEndPunto>;
begin
  E := EndsConPunto(T);
  Assert.IsTrue(Length(E) = 1, 'uno: ' + IntToStr(Length(E)));
  Assert.AreEqual(Pos('end.', T), E[0].Ini, 'donde empieza su end');
  Assert.AreEqual(Length(T) + 1, E[0].Fin, 'detras de su punto');
  // las dos ramas de un IFDEF, y el punto dos lineas abajo: los dos, en orden
  E := EndsConPunto(CodigoPascal(DOS));
  Assert.IsTrue(Length(E) = 2, 'dos: ' + IntToStr(Length(E)));
  Assert.IsTrue(E[0].Ini < E[1].Ini, 'en orden');
  Assert.AreEqual(Length(DOS) - Length(#13#10'{$ENDIF}') + 1, E[1].Fin, 'el segundo acaba en su punto');
  Assert.IsTrue(Length(EndsConPunto('&end.')) = 0, 'un &end es un identificador');
  Assert.IsTrue(Length(EndsConPunto('Weekend.')) = 0, 'dentro de otro nombre');
  Assert.IsTrue(Length(EndsConPunto('Señend.')) = 0, 'tambien detras de un acento');
  Assert.IsTrue(Length(EndsConPunto(CodigoPascal('{ end. }'#13#10'S := ''end.'';'#13#10'// end.'))) = 0,
    'ni comentado ni en una cadena');
  Assert.IsTrue(Length(EndsConPunto('END .')) = 1, 'con cualquier mayuscula y un blanco');
end;

procedure TIdentificadorTests.LaClaveNoLlevaElIdiomaDelUsuario;
begin
  // V98 de la 1.23.1: las claves de la biblioteca (Lsp.Discovery) se escribian
  // con LowerCase y sus lectores las montaban con .ToLower, que lleva el casing
  // del idioma (LCMAP_LINGUISTIC_CASING): con el turco 'IOUtils' no es 'ioutils'
  // y el resolutor del uses no veia System.IOUtils (el E2004 de V79 otra vez). La
  // clave es invariante, y la consulta (EnLaBiblioteca) usa la misma
  Assert.AreEqual('system.ioutils', ClaveDeIdentificador('System.IOUtils'), 'la clave, invariante');
  Assert.AreNotEqual('system.ioutils', 'System.IOUtils'.ToLower($041F), 'el turco: .ToLower da la i sin punto');
  Assert.IsTrue(EnLaBiblioteca([ClaveDeIdentificador('System.IOUtils'), ClaveDeIdentificador('UÁrbol')], 'uáRBOL'),
    'una unidad no ASCII se encuentra con otra caja');
  Assert.IsTrue(EnLaBiblioteca([ClaveDeIdentificador('System.IOUtils'), ClaveDeIdentificador('UÁrbol')], 'SYSTEM.IOUTILS'),
    'y una ASCII');
  Assert.AreNotEqual(ClaveDeIdentificador('UÁrbol'), LowerCase('UÁrbol'), 'el LowerCase del escritor de antes no la plegaba');
end;

procedure TIdentificadorTests.ElPliegueNoLlevaElIdiomaDelUsuario;
begin
  // V108 de la 1.23.1: EL pliegue de lo que no es una ruta (SinMayusculas)
  // es el invariante. .ToLower lleva el casing del idioma (medido con
  // LCMapStringEx el 28-oct-2026): con el turco INIT no es init, y una
  // busqueda de items no encuentra Items; LowerCase solo pliega A-Z
  Assert.AreEqual('init', SinMayusculas('INIT'), 'una palabra del contrato');
  Assert.AreNotEqual('init', 'INIT'.ToLower($041F), 'el turco: .ToLower da la i sin punto');
  Assert.AreEqual(SinMayusculas('items'), SinMayusculas('Items'), 'buscar sin mayusculas casa en cualquier idioma');
  Assert.AreNotEqual('items'.ToLower($041F), 'Items'.ToLower($041F), 'con el turco no casaban');
  Assert.AreEqual('gestoría', SinMayusculas('GESTORÍA'), 'y las letras acentuadas');
  Assert.AreNotEqual('gestoría', LowerCase('GESTORÍA'), 'LowerCase no las pliega');
  Assert.AreEqual(Length('İK'), Length(SinMayusculas('İK')), 'del mismo largo: las columnas de una busqueda no se mueven');
  // ...y lo que distingue el invariante del idioma de ESTA maquina, para que el
  // mutante .ToLower salga rojo tambien en es-ES: la I con punto se queda
  Assert.AreEqual('İ', SinMayusculas('İ'), 'la I con punto no es la i (invariante, no el idioma de la maquina)');
  Assert.AreEqual('i', string('İ').ToLower($0C0A), 'el castellano si la plegaba a la i');
  Assert.AreEqual(SinMayusculas('Unit'), ClaveDeIdentificador('Unit'), 'la clave de un identificador es este pliegue');
end;

procedure TDirectivasTests.LasDeFicheroPorSuNombre;
var
  D: TArray<TDirectivaPascal>;
begin
  // la gemela de CondicionalDe (C12 del revisor del paisaje del cierre de la 1.26):
  // cada nombre en su clase, en mayusculas como los da DirectivasPascal
  for var N in ['I', 'INCLUDE'] do
    Assert.IsTrue(DirectivaDeFicheroDe(N) = dfInclude, N);
  for var N in ['R', 'RESOURCE'] do
    Assert.IsTrue(DirectivaDeFicheroDe(N) = dfRecurso, N);
  for var N in ['L', 'LINK'] do
    Assert.IsTrue(DirectivaDeFicheroDe(N) = dfObjeto, N);
  for var N in ['IFDEF', 'DEFINE', 'APPTYPE', 'INCLUDES', 'RX', ''] do
    Assert.IsTrue(DirectivaDeFicheroDe(N) = dfNinguna, N);
  D := DirectivasPascal('{$r *.res} {$link a.o}');
  Assert.AreEqual<Integer>(2, Length(D));
  Assert.IsTrue(DirectivaDeFicheroDe(D[0].Nombre) = dfRecurso, 'r en minusculas');
  Assert.IsTrue(DirectivaDeFicheroDe(D[1].Nombre) = dfObjeto, 'link en minusculas');
  // ...y lo que abre una: llave-dolar o parentesis-asterisco-dolar, no un
  // comentario cualquiera ni lo que se sale del texto
  Assert.IsTrue(AbreDirectiva('x {$R a}', 3), 'llave-dolar');
  Assert.IsTrue(AbreDirectiva('(*$I a*)', 1), 'parentesis-asterisco-dolar');
  Assert.IsFalse(AbreDirectiva('{ $R }', 1), 'un comentario con un dolar dentro');
  Assert.IsFalse(AbreDirectiva('(* $ *)', 1), 'otro');
  Assert.IsFalse(AbreDirectiva('{', 1), 'el final del texto');
  // la marca de DirectivasPascal, que miraba la apertura a mano
  Assert.IsTrue(AbreDirectiva('{%CLASSGROUP ''x''}', 1, '%'), 'llave-porcentaje');
  Assert.IsFalse(AbreDirectiva('{$R a}', 1, '%'), 'otra marca no es esta');
end;

procedure TLexicoTests.ElMenorQueAlReves;

  procedure Es(const ADe, AEsperado: string);
  begin
    var Sale := ComparacionesAlReves(ADe);
    Assert.AreEqual(AEsperado, Sale, ADe);
    Assert.AreEqual(Length(ADe), Length(Sale), 'la longitud de ' + ADe);
  end;

begin
  Es('if A < B then', 'if A > B then');
  Es('if A <= B then', 'if A >= B then');
  Es('if A<=B then', 'if A>=B then');
  Es('while X.Y < 10 do', 'while X.Y > 10 do');
  Es('if (A < B) and (C > D) then', 'if (A > B) and (C > D) then');
  Es('R := A < B; S := C > D;', 'R := A > B; S := C > D;');
  Es('if A <> B then', 'if A <> B then');
  Es('const C = TOPE < 20;', 'const C = TOPE < 20;');
  // lo que es, o puede ser, un generico
  Es('L: TList<Integer>;', 'L: TList<Integer>;');
  Es('D: TDictionary<string, TList<Integer>>;', 'D: TDictionary<string, TList<Integer>>;');
  Es('TPar<K, V>=class', 'TPar<K, V>=class');
  Es('TGen<T: class, constructor; U: record> = class', 'TGen<T: class, constructor; U: record> = class');
  Es('if P.Dame<Integer>(X) < Y then', 'if P.Dame<Integer>(X) > Y then');
  Es('F(A < B, C > D)', 'F(A < B, C > D)'); // la ambigua de siempre: en la duda, como esta
  // lo que no es codigo
  Es('S := ''a < b''; // c < d', 'S := ''a < b''; // c < d');
  Es('{$IF CompilerVersion < 36} X { y < z }', '{$IF CompilerVersion < 36} X { y < z }');
  Es('', '');
  Es('A <', 'A >');
  // donde el motor calcula el valor y hover lo ensena, tal cual (revisor de la 1.38)
  Es('const M = CompilerVersion < 40; N = 5 <= 3; var X: Boolean; begin X := A < B; end;',
    'const M = CompilerVersion < 40; N = 5 <= 3; var X: Boolean; begin X := A > B; end;');
  Es('procedure P(A: Boolean = T < 20; const B: Integer = 3); begin if B < 2 then Exit; end;',
    'procedure P(A: Boolean = T < 20; const B: Integer = 3); begin if B > 2 then Exit; end;');
  Es('begin const K = A < B; if K and (C < D) then; X := C < D; end;',
    'begin const K = A < B; if K and (C > D) then; X := C > D; end;');
  Es('begin F(procedure(X: Integer) begin if X < 1 then Exit; end); Y := A < B; end;',
    'begin F(procedure(X: Integer) begin if X > 1 then Exit; end); Y := A > B; end;');
end;

procedure TIdentificadorTests.LaPalabraDelNombre;
begin
  // la del disenador: Ok no es de Lookup ni de OkayClick, Edit1 no es de Edit10Change
  Assert.IsTrue(EsPalabraDelNombre('OkClick', 1, 2), 'Ok de OkClick');
  Assert.IsFalse(EsPalabraDelNombre('Lookup', 3, 2), 'ok de Lookup');
  Assert.IsFalse(EsPalabraDelNombre('OkayClick', 1, 2), 'Ok de OkayClick');
  Assert.IsTrue(EsPalabraDelNombre('Edit1Click', 1, 5), 'Edit1 de Edit1Click');
  Assert.IsFalse(EsPalabraDelNombre('Edit10Change', 1, 5), 'Edit1 de Edit10Change');
  Assert.IsTrue(EsPalabraDelNombre('Edit1_Change', 1, 5), 'Edit1 de Edit1_Change');
  // la de delphi_test (B4 de la 1.29): la palabra, no un trozo de otra
  Assert.IsTrue(EsPalabraDelNombre('MyAppTests', 6, 5), 'Tests de MyAppTests');
  Assert.IsTrue(EsPalabraDelNombre('unit_tests', 6, 5), 'tests de unit_tests');
  Assert.IsTrue(EsPalabraDelNombre('Tests.Core', 1, 5), 'Tests de Tests.Core');
  Assert.IsFalse(EsPalabraDelNombre('Latest', 3, 4), 'test de Latest');
  Assert.IsFalse(EsPalabraDelNombre('Inspector', 3, 4), 'spec de Inspector');
  Assert.IsFalse(EsPalabraDelNombre('MyAppTests', 6, 4), 'Test de MyAppTests: detras va una s');
  // fuera del nombre, nunca
  Assert.IsFalse(EsPalabraDelNombre('Ok', 2, 2), 'se sale por detras');
  Assert.IsFalse(EsPalabraDelNombre('Ok', 0, 2), 'antes del principio');
end;

initialization
  TDUnitX.RegisterTestFixture(TDirectivasTests);
  TDUnitX.RegisterTestFixture(TLexicoTests);
  TDUnitX.RegisterTestFixture(TIdentificadorTests);
  TDUnitX.RegisterTestFixture(TCabeceraYEndTests);

end.
