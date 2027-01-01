unit Bat.RenameRevisores138;

{ 1.38: lo que los revisores del 25-dic-2026 encontraron en el rename con el compilador de juez (rev5 y rev8), cada
  caso reproducido antes de arreglarlo. Todos ROJOS contra el commit 4b7a3a75.

    N1 un campo y una variable de la unidad con el MISMO nombre: pedido el campo, cambia el campo y la variable se queda
       (su declaracion y sus usos en otros dos ficheros). ROJO: se renombraban los dos, en verde - el motor confirma por
       error un uso de la variable, el compilador lo manda a la variable, y eso la hacia "nuestra"; hasta la 1.37 se
       negaba con RENAME-017
    N2 una unidad que trae CODIGO por un include: el compilador apunta los usos del include en el documento de la unidad
       con el numero de linea de DENTRO del include. ROJO: en esa linea y esa columna de la unidad habia un tocayo, y se
       escribio (la cabecera de un metodo de otra clase); el proyecto dejaba de compilar
    N3 un fuente ANSI con una letra acentuada delante de un uso: el compilador cuenta las columnas en los bytes del
       fichero. ROJO: se negaba (RENAME-017) lo que en el mismo fuente en UTF-8 se aplicaba; y el acento sigue en su byte
    N4 un metodo con 30 tocayos de otra clase: se renombra. ROJO: RENAME-017 - la lista de parecidos iba cortada a 25 y
       los de detras seguian negando sin que nadie los mirase
    N5 un project group donde OTRO proyecto compila un fichero que el rename cambia, con SU propia unidad de ese nombre:
       se compila tambien, y lo que le rompe se DICE. ROJO: quedaba roto y la respuesta era verde
    N6 con un error del compilador los usos no se comparan: compilerChecked es false y la nota lo dice. ROJO: true, y
       arreglado el error quedaba un uso que habia cambiado de declaracion sin que nadie lo dijese
    N7 treinta usos que cambian de declaracion: los treinta en compilerFindings. ROJO: 25, y la nota decia 30
    N8 lo que el indice del compilador no dice (una llamada sobre una instancia de una clase generica): RENAME-044 lo
       nombra. ROJO: afirmaba que todo uso iba a la misma declaracion, y el programa hacia otra cosa

    N9 un rename que ya era "no" sin compilar (el nombre nuevo ya esta escrito: RENAME-021) no compila antes el proyecto.
       ROJO contra el commit d2cf0e4f: lo compilaba entero, con el cerrojo de escritura cogido (se ve con un proyecto
       que no compila: la respuesta traia RENAME-045)
    N10 ...y si el motor dejo dudas (RENAME-017), la respuesta dice que al compilador no se le pregunto (RENAME-048)

  ...y la segunda pasada, esa misma tarde (rev10 y rev11), ROJOS contra el commit 96523b8a:

    N11 N5 con el proyecto del rename llegando a la unidad compartida por su SEARCH PATH: la trae el compilador, y el otro
       proyecto se compila tambien. ROJO: los testigos se elegian antes, el otro quedaba roto y la respuesta era verde,
       con un RENAME-024 ("se quedan como estan") de la linea que cambiaba
    N12 un campo que se llama como una rutina de la RTL que usa otra rutina de la unidad: cambia el campo, y el uso de la
       de la RTL se queda (en lookalikes). ROJO: el motor lo confirma por error, y el rename rompia el proyecto
    N13 una variable LOCAL de una unidad que ningun proyecto compila: no se compila el proyecto de al lado. ROJO: entero
    N14 en un project group, un miembro de otra clase con el mismo nombre en un fichero que solo compila OTRO proyecto: lo
       juzga el motor de ese, y no niega. ROJO: RENAME-018
    N15 una rutina con un begin en cada rama de un IFDEF y, detras, un tipo: la local de la rutina de despues es de ELLA.
       ROJO contra 96523b8a: era de la primera, que el lector alargaba hasta el end. de la unidad

  ...y la tercera, esa noche (rev12), ROJOS contra el commit d9b722dc:

    N16 un ALIAS de un tipo de la RTL (type TIdent = Integer): cambia su declaracion y todos sus usos. ROJO: el compilador
       manda el uso de un alias al tipo de detras, y el de una variable se quedaba con el nombre viejo. Con otro alias del
       mismo tipo y del mismo nombre en otra unidad el compilador no los distingue: se niega (RENAME-017), sin escribir
    N17 la clase de un form suelto, con un proyecto al lado que no compila: se renombra sin compilarlo. ROJO: lo compilaba
       entero, y contestaba con el error de ese proyecto

    N18 una clase con otra del MISMO nombre en otra unidad del proyecto, las dos con sus metodos (una generica, y la de al
       lado en una unidad con punto): cambia la suya, y la otra se queda. ROJO contra 59a439d1, el arreglo de N16 (lo vio
       R4 de test_referencias_familia_1192 en la regresion entera): RENAME-017 por la cabecera del metodo de la otra
    N19 ...y nombradas con su unidad delante (UHA.TPieza, Otra.UHB.TPieza), la manera de distinguirlas: cambian los usos de
       la suya. ROJO hasta 8d4920ae, y en la 1.37.0 (lo vio la prueba en vivo de la candidata, 26-dic-2026): RENAME-017, dcc
       apunta el tipo en la columna de la UNIDAD y al nombre no le pone nada. Y Valor.Valor, una variable y su campo
    N20 un campo con variables EN LINEA de su nombre en otra unidad, y una en un metodo de su clase que lo tapa: cambian el
       campo y sus usos, y ellas se quedan. ROJO hasta 8d4920ae y en la 1.37.0 (renombrando al azar simbolos de este
       servidor): RENAME-017, de una variable en linea dcc no apunta nada. Y la trampa: el campo de una generica por su
       instancia, junto a una de esas, que tampoco lo apunta y SI es el nuestro: o lo cambia o se niega
    N21 un alias que se llama COMO lo que nombra, el de una unidad de fachada (type TPieza = UA.TPieza; TStringList =
       System.Classes.TStringList): pedido el alias cambian sus usos y no los de la clase, y al reves; tambien en cadena. ROJO
       de 59a439d1 a 440b1eec (la 1.37.0 se negaba): dcc manda la mitad de los usos del alias a la clase de detras, con el
       mismo nombre, y se renombraba a medias: no compilaba. Y (guarda) una clase que HEREDA de su homonima, que no es un alias.
       Tambien uno con una directiva entre el = y el tipo, y uno LOCAL de una rutina que tapa al de otra unidad: ese compilaba
       a medias y el programa hacia otra cosa

  ...y en lo que contesta el motor corregido (rev6), tres regresiones respecto a lo de antes del 25-dic:

    E1 la declaracion del metodo de una interfaz cuando otras cuatro interfaces de la unidad declaran uno igual: definition
       contesta su linea. ROJO: nada (LSP-003 en references y rename) - las otras declaraciones callan, y el tope de
       calladas cortaba antes de llegar al uso que la senala
    E2 hover sobre la llamada a un metodo con la cabecera en dos lineas: su firma entera. ROJO: la primera linea de la
       cabecera y un LSP-067 ("otra del mismo nombre") que no era verdad
    E3 definition desde el uso de una rutina con un parametro, o un resultado, de un tipo que falta (codigo que aun no
       compila): su cabecera. ROJO: nada - se tomaba por una declaracion inventada por el motor
    E4 definition desde la declaracion de una propiedad en una unidad de 12.000 lineas donde su nombre sale como TROZO de
       otros: en lo que tarda una pregunta. ROJO contra 96523b8a: 9 a 14 s, recorria la unidad dos veces antes de preguntar

    E5 definition y rename desde la DECLARACION de una propiedad, la de una interfaz y un metodo de interfaz que su unidad no
       usa (los usan desde otra): su linea; y la propiedad se renombra, con otra del mismo nombre en otra clase. ROJO hasta
       8d4920ae y en la 1.37.0: LSP-003, "pointing at text that is not a symbol", en la posicion que da delphi_symbols
    E6 definition y rename desde el nombre de una propiedad que se llama como su TIPO (property Estado: Estado): la propiedad.
       ROJO, tambien en la 1.37.0: el motor da el tipo, y se renombraba el tipo
    E7 (guarda) lo que el arreglo de E6 no puede estropear, y la primera vez estropeo: una clase con un solo metodo y su
       forward (la "otra mitad" que da el motor es la cabecera de ese metodo), y un metodo generico con un parametro por
       defecto, desde su implementacion
    E8 un campo que se llama como una palabra reservada (&Type): definition y rename desde su declaracion. ROJO con lo que
       llevaba la 1.38 hasta el 26-dic: LSP-003; la 1.37.0 daba su definicion, y el rename no (el motor calla en sus usos, y
       el compilador los sabe)

  De tests\python\test_rename_revisores_138.py. }

interface

implementation

uses
  System.JSON, System.Types, Bat.PruebaRename, Bat.BancoRename.Proyectos, System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}


const
  // el de aqui lleva tambien lo que va entre el uses y el begin
  PROG = 'program %s;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  %s;'#10'%sbegin'#10'%s'#10'end.'#10;
  USA_CUENTA = 'uses %s;'#10'function Cuenta: Integer;'#10'var'#10'  X: TPieza;'#10'begin'#10'  X := TPieza.Create;'#10'  Result := X.Vale;'#10 +
    '  X.Free;'#10'end;';

type
  TRenameRevisores138 = class(TPruebaRename)
  strict private
    function LoDelOtro: Boolean;
    function Motor(const Tool: string; const Args: array of const; Tope: Integer = 45): string;
    function LeeUno(const LaBase: string; const Rel: string): string;
    function Alias(const U: string; const F: string): string;
    function Par(const U: string; N: Integer): string;
    function Pza(const U: string; N: Integer): string;
    function Usa(K: Integer; const C: string): string;
  public
    procedure Mide; override;
  end;

{ Al otro proyecto del grupo, P2, le rompe la unidad compartida, y se dice con su nombre. }
function TRenameRevisores138.LoDelOtro: Boolean;
begin
  Result := Alguno(JLeido['compilerFindings'].Lista, function(const H: TJson): Boolean
    begin
      Result := (H['project'].Txt = 'P2.dproj') and (ExtractFileName(UnoUOtro(H['path'].Txt, H['file'].Txt)) = 'UShared.pas') and
        H['says'].Txt.Contains('E2003');
    end);
end;

{ La llamada, repetida mientras el motor diga que aun indexa (LSP-025) }
function TRenameRevisores138.Motor(const Tool: string; const Args: array of const; Tope: Integer = 45): string;
begin
  var T0 := Segundos;
  var R: string := '';
  while Segundos - T0 < Tope do
  begin
    R := Llama(Tool, Args, 60);
    if not Es(R, SR_LSP_WARMING) then
      Break;
    Sleep(2000);
  end;
  Result := R;
end;

{ Linea y caracter, 0-based, de AIdent (una letra dentro) en la primera linea de ese texto que lleva AAguja. }
function Sitio(const ATexto, AAguja, AIdent: string): TPoint;
begin
  var Ls := Lineas(ATexto);
  Result.X := IndiceDe(Ls, function(const L: string): Boolean
    begin
      Result := L.Contains(AAguja);
    end);
  Exige(Result.X >= 0, 'no esta en el texto: ' + AAguja);
  Result.Y := Ls[Result.X].IndexOf(AIdent, Ls[Result.X].IndexOf(AAguja)) + 1;
end;

function TRenameRevisores138.LeeUno(const LaBase: string; const Rel: string): string;
begin
  Result := TextoUtf8(LaBase + '\' + string.Join('\', Rel.Split(['/']))).Replace(#13#10, #10);
end;

function TRenameRevisores138.Alias(const U: string; const F: string): string;
begin
  Result := Format(UNI, [U, Format('type'#10'  TIdent = Integer;'#10'function %s(A: TIdent): TIdent;', [F]),
    Format('function %s(A: TIdent): TIdent;'#10'var'#10'  L: TIdent;'#10'begin'#10'  L := A;'#10'  Result := L;'#10'end;',
    [F])]);
end;

function TRenameRevisores138.Par(const U: string; N: Integer): string;
begin
  Result := Format(UNI, [U, Format('type'#10'  TPar<T> = class'#10'    function Dame(const V: T): Integer;'#10'  ' +
      'end;'#10'  TSolo = class'#10'    function Dame: Integer;'#10'  end;'#10'function Prueba%d: Integer;', [N]),
    Format('function TPar<T>.Dame(const V: T): Integer;'#10'begin'#10'  Result := %d;'#10'end;'#10'function TSolo.Dame: ' +
        'Integer;'#10'begin'#10'  Result := %d;'#10'end;'#10'function Prueba%d: Integer;'#10'var'#10'  G: ' +
        'TPar<string>;'#10'begin'#10'  G := nil;'#10'  Result := G.Dame('''') + TSolo.Create.Dame;'#10'end;', [N, N * 10, N])]);
end;

function TRenameRevisores138.Pza(const U: string; N: Integer): string;
begin
  Result := Format(UNI, [U, '''
    type
      TPieza = class
        function Dice: Integer;
      end;
    ''', Format('function TPieza.Dice: Integer;'#10'begin'#10'  Result := %d;'#10'end;', [N])]);
end;

function TRenameRevisores138.Usa(K: Integer; const C: string): string;
begin
  Result := Format('procedure Usa%d(C: TCaja);'#10'begin'#10'%s'#10'end;'#10, [K, C]);
end;

procedure TRenameRevisores138.Mide;
var
  Aguja: string;
  Cambian: Integer;
  D: TJson;
  Donde: TPoint;
  Ident: string;
  Nombre: string;
  Nuevo: string;
  Que: string;
begin
  var Casa := Base + '\casa';
  CreaCarpeta(Casa);
  Arranca(['LOCALAPPDATA=' + Casa], 240, '', '', 'rename-revisores');
  var UA := Format(UNI, ['UA', 'function Suma(A, B: Integer): Integer;', '''
    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;
    ''']);
  PonElDcc('N0 preparacion: el dcc64 de la instalacion activa');
  // N1: un campo y una variable de la unidad con el mismo nombre
  var B := Proyecto('campo', ['App/P.dpr', Format(PROG, ['P', 'UCV in ''UCV.pas'','#10'  UOtra in ''UOtra.pas''', 'var'#10'  C: TC1;'#10, '''
      C := TC1.Create;
      C.Haz1;
      Usa1;
      Writeln(C.Lee, Niv, Otra);
    ''']), 'App/UCV.pas', Format(UNI, ['UCV', '''
    type
      TC1 = class
      private
        Niv: Integer;
      public
        procedure Haz1;
        function Lee: Integer;
      end;
    var
      Niv: Integer = 0;
    procedure Usa1;
    ''', '''
    procedure TC1.Haz1;
    begin
      Niv := 1;
    end;
    function TC1.Lee: Integer;
    begin
      Result := Niv;
    end;
    procedure Usa1;
    begin
      Niv := 2;
    end;
    ''']), 'App/UOtra.pas', Format(UNI, ['UOtra', 'function Otra: Integer;', '''
    uses UCV;
    function Otra: Integer;
    begin
      Result := Niv + 40;
    end;
    '''])]);
  var Antes := Sale(B);
  var Otros: TArray<string> := [LeeUno(B, 'App/UOtra.pas'), LeeUno(B, 'App/P.dpr')];
  Renombra(B, 'App/UCV.pas', '    Niv: Integer;', 'Niv', 'Nivel');
  var U := LeeUno(B, 'App/UCV.pas');
  Check('N1 pedido el campo: cambian el campo y sus dos usos, y la variable del mismo nombre se queda como estaba',
    JLeido['applied'].Si and U.Contains('    Nivel: Integer;') and U.Contains('  Nivel := 1;') and
    U.Contains('Result := Nivel;') and U.Contains('  Niv: Integer = 0;') and U.Contains('  Niv := 2;') and
    Iguales([LeeUno(B, 'App/UOtra.pas'), LeeUno(B, 'App/P.dpr')], Otros), Dice([Copy(R, 1, 500), Cola(U, 300)]));
  Check('N1 ...y el programa escribe lo mismo', (Sale(B) = Antes) and
    (Antes = '1242'), Antes);
  // (guarda: verde tambien antes - los ficheros de la variable no llegan a entrar entre los que se escriben)
  Check('N1 ...y "filesTouched" cuenta lo que cambia: el fichero del campo, no los dos de la variable',
    JLeido['filesTouched'].Num = 1, JLeido['filesTouched'].Txt);
  // N2: una unidad con codigo incluido (en la linea 12, columna 12, de la unidad y del include)
  B := Proyecto('include', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UX in ''UX.pas''', '', '  Writeln(X1);']), 'App/UA.pas', UA, 'App/UX.pas', '''
    unit UX;
    interface
    type
      TX = class
        function Suma: Integer;
      end;
    function X1: Integer;
    implementation
    uses UA;


    function TX.Suma: Integer;
    begin
      Result := 0;
    end;
    function X1: Integer;
    begin
    {$I cuerpo.int}
    end;
    end.

    ''', 'App/cuerpo.int', string.Join('', CadaNumero(0, 10, function(K: Integer): string
begin
  Result := Format('  Result := %d;'#10, [K]);
end)) + '  Result := Suma(1, 2);'#10]);
  Antes := Sale(B);
  var Ux := LeeUno(B, 'App/UX.pas');
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  Check('N2 una unidad con codigo incluido: el tocayo de su linea 12 no se escribe "por lo que dice el compilador"',
    LeeUno(B, 'App/UX.pas') = Ux, LeeUno(B, 'App/UX.pas').Substring(150, 180));
  Check('N2 ...y el proyecto sigue compilando y escribiendo lo mismo (o el rename se nego)',
    (Sale(B) = Antes) and (Antes = '3') or JLeido['applied'].No,
    Dice([Antes, Copy(R, 1, 400)]));
  // N3: un fuente ANSI con un acento delante del uso
  var C7 := Format(UNI, ['UCaja', '''
    type
      TCaja = class
      private
        Total: Integer;
      public
        procedure Sumar(Total: Integer);
        function Leer: Integer;
      end;
    ''', '''
    procedure TCaja.Sumar(Total: Integer);
    begin
      Self.Total := Self.Total + {más} Total;
    end;
    function TCaja.Leer: Integer;
    begin
      Result := Total;
    end;
    ''']);
  B := Proyecto('ansi', ['App/P.dpr', Format(PROG,
    ['P', 'UCaja in ''UCaja.pas''', '', '  with TCaja.Create do begin Sumar(3); Sumar(4); Writeln(Leer); end;'])]);
  var Caja := B + '\App\UCaja.pas';
  EscribeCrudo(Caja, AAnsi(C7.Replace(#10, #13#10)));
  EscribeElDproj(B, 'App/P.dpr', nil);
  var LasLineas := C7.Split([#10]);
  var K := IndexStr('    Total: Integer;', LasLineas);
  R := Llama('delphi_rename_symbol', ['path', Caja, 'line', K, 'character', LasLineas[K].IndexOf('Total'), 'newname',
    'Acumulado', 'mode', 'apply'], 200);
  JLeido := TJson.De(R);
  var ElCrudo := Crudo(Caja);
  Check('N3 un fuente ANSI con un acento delante de un uso: aplicado y comprobado por el compilador, como el mismo en UTF-8',
    JLeido['applied'].Si and JLeido['compilerChecked'].Si and (Veces('Acumulado', ElCrudo) = 4) and
    ElCrudo.Contains('{más} Total;') and ElCrudo.Contains('Sumar(Total: Integer)'),
    Dice([Copy(R, 1, 500), ElCrudo.Substring(150, 270)]));
  Check('N3 ...el acento sigue en su byte de la pagina ANSI, y el programa escribe lo mismo', not ElCrudo.Contains('Ã') and
    (Sale(B) = '7'), ElCrudo.Substring(300, 120));
  // N4: un metodo con 30 tocayos de otra clase
  B := Proyecto('muchos', ['App/P.dpr', Format(PROG, ['P', 'UDos in ''UDos.pas''', '''
    var
      A: TA;
      B: TB;
      N: Integer;

    ''', '''
      A := TA.Create;
      B := TB.Create;
      N := A.Dame;

    ''' + string.Join('', CadaNumero(0, 29, function(X_2: Integer): string
begin
  Result := '  N := N + B.Dame;'#10;
end)) + '  Writeln(N);']), 'App/UDos.pas', Format(UNI, ['UDos', '''
    type
      TA = class
      public
        function Dame: Integer;
      end;
      TB = class
      public
        function Dame: Integer;
      end;
    ''', '''
    function TA.Dame: Integer;
    begin
      Result := 1;
    end;
    function TB.Dame: Integer;
    begin
      Result := 2;
    end;
    '''])]);
  Renombra(B, 'App/UDos.pas', 'function TA.Dame', 'Dame', 'Toma');
  var P := LeeUno(B, 'App/P.dpr');
  Check('N4 un metodo con 30 tocayos de otra clase: aplicado, cambia el suyo y los 30 del otro se quedan',
    JLeido['applied'].Si and P.Contains('N := A.Toma;') and (Veces('B.Dame;', P) = 30) and
    (Sale(B) = '61'), Copy(R, 1, 500));
  // N5: un project group donde otro proyecto compila lo que cambia, con su propia unidad de ese nombre
  B := Proyecto('grupo', ['Comun/UShared.pas', Format(UNI, ['UShared', 'function Dame: Integer;', '''
    uses UConfig;
    function Dame: Integer;
    begin
      Result := Valor * 10;
    end;
    ''']), 'Uno/UConfig.pas', Format(UNI, ['UConfig', 'function Valor: Integer;', '''
    function Valor: Integer;
    begin
      Result := 1;
    end;
    ''']), 'Dos/UConfig.pas', Format(UNI, ['UConfig', 'function Valor: Integer;', '''
    function Valor: Integer;
    begin
      Result := 2;
    end;
    ''']), 'Uno/P1.dpr', Format(PROG, ['P1', 'UShared in ''..\Comun\UShared.pas'','#10'  UConfig in ''UConfig.pas''', '', '  Writeln(Dame);']), 'Dos/P2.dpr', Format(PROG, ['P2', 'UShared in ''..\Comun\UShared.pas'','#10'  UConfig in ''UConfig.pas''', '', '  Writeln(Dame);'])], ['Uno/P1.dpr', 'Dos/P2.dpr']);
  EscribeElGrupo(B, 'Los2.groupproj', ['Uno/P1.dpr', 'Dos/P2.dpr']);
  Renombra(B, 'Uno/UConfig.pas', 'function Valor', 'Valor', 'Cifra');
  Check('N5 otro proyecto del grupo compila un fichero que cambia: se compila tambien, y lo que le rompe se dice (con ' +
      'su proyecto)', JLeido['applied'].Si and LoDelOtro and JLeido['compilerChecked'].No, Dice([JLeido['compilerFindings'].Txt, Copy(R, 1, 400)]));
  // N6: con un error, los usos no se comparan
  B := Proyecto('error', ['App/P.dpr', Format(PROG, ['P', '''
    UA in 'UA.pas',
      UB in 'UB.pas',
      UB2 in 'UB2.pas',
      UC in 'UC.pas',
      UC2 in 'UC2.pas'
    ''', '', '  Writeln(Dame, '' '', Dame2);']), 'App/UA.pas', UA, 'App/UB.pas', Format(UNI, ['UB', 'function Total(A, B: Integer): Integer;', '''
    function Total(A, B: Integer): Integer;
    begin
      Result := A * B * 100;
    end;
    ''']), 'App/UB2.pas', Format(UNI, ['UB2', 'function Total(const S: string): Integer;', '''
    function Total(const S: string): Integer;
    begin
      Result := Length(S);
    end;
    ''']), 'App/UC.pas', Format(UNI, ['UC', 'function Dame: Integer;', '''
    uses UA, UB;
    function Dame: Integer;
    begin
      Result := Suma(2, 3);
    end;
    ''']), 'App/UC2.pas', Format(UNI, ['UC2', 'function Dame2: Integer;', '''
    uses UA, UB2;
    function Dame2: Integer;
    begin
      Result := Suma(2, 3);
    end;
    '''])]);
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  Check('N6 con un error del compilador los usos no se comparan: compilerChecked es false, y la nota lo dice',
    JLeido['applied'].Si and JLeido['compilerChecked'].No and Es(JLeido['note'].Txt, SN_RENAME_EL_COMPILADOR_FMT) and
    TRegEx.Match(JLeido['note'].Txt, PatronDeFormato(SF_RENAME_SALIDA_DE_ERRORES)).Success and
    JLeido['note'].Trae('compares no uses'), Dice([JLeido['compilerChecked'].Txt, Copy(JLeido['note'].Txt, 1, 700)]));
  // N7: treinta usos que cambian de declaracion
  B := Proyecto('treinta', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UB in ''UB.pas'','#10'  UC in ''UC.pas''', '', '  Writeln(Dame);']), 'App/UA.pas', UA, 'App/UB.pas', Format(UNI, ['UB', 'function Total(A, B: Integer): Integer;', '''
    function Total(A, B: Integer): Integer;
    begin
      Result := A * B * 100;
    end;
    ''']), 'App/UC.pas', Format(UNI, ['UC', 'function Dame: Integer;', '''
    uses UA, UB;
    function Dame: Integer;
    begin
      Result := 0;

    ''' + string.Join('', CadaNumero(0, 29, function(I: Integer): string
begin
  Result := Format('  Result := Result + Suma(%d, 1);'#10, [I]);
end)) + 'end;'])]);
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  Check('N7 treinta usos que cambian de declaracion: los treinta van en compilerFindings', JLeido['applied'].Si and
    (Length(JLeido['compilerFindings'].Lista) = 30) and JLeido['note'].Trae('UC.pas'),
    Dice([Length(JLeido['compilerFindings'].Lista), Copy(JLeido['note'].Txt, 1, 300)]));
  // N8: lo que el indice no dice
  B := Proyecto('generica', ['App/P.dpr', Format(PROG, ['P', 'UGenL in ''UGenL.pas'','#10'  UUso in ''UUso.pas''', '', '  Writeln(Cuenta);']), 'App/UGenL.pas', Format(UNI, ['UGenL', '''
    uses System.Generics.Collections;
    type
      TLista<T> = class(TList<T>)
      public
        procedure Vaciar;
      end;
    ''', '''
    procedure TLista<T>.Vaciar;
    begin
      while Count > 0 do
        Delete(0);
      Add(Default(T));
    end;
    ''']), 'App/UUso.pas', Format(UNI, ['UUso', 'function Cuenta: Integer;', '''
    uses UGenL;
    function Cuenta: Integer;
    var
      L: TLista<Integer>;
    begin
      L := TLista<Integer>.Create;
      L.Add(1);
      L.Add(2);
      L.Clear;
      Result := L.Count;
      L.Free;
    end;
    '''])]);
  Renombra(B, 'App/UGenL.pas', 'procedure Vaciar', 'Vaciar', 'Clear');
  Check('N8 un nombre que captura una llamada sobre una instancia de una generica: RENAME-044 dice que eso no lo ve',
    JLeido['applied'].Si and Es(JLeido['compilerNote'].Txt, SN_RENAME_COMPILADO_FMT) and
    JLeido['compilerNote'].Trae('generic class') and JLeido['compilerNote'].Trae('interface'),
    Copy(JLeido['compilerNote'].Txt, 1, 500));
  // N9: lo que se niega sin compilar no compila antes
  var Ua2 := Format(UNI, ['UA', 'function Suma(A, B: Integer): Integer;'#10'function Otra(A: Integer): Integer;', '''
    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;
    function Otra(A: Integer): Integer;
    begin
      Result := A;
    end;
    ''']);
  B := Proyecto('barata', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UX in ''UX.pas''', '', '  Writeln(Suma(1, 2));']), 'App/UA.pas', Ua2, 'App/UX.pas', Format(UNI, ['UX', 'procedure Nada;', '''
    procedure Nada;
    begin
      EstoNoExiste(1);
    end;
    '''])]);
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Otra', 'preview');
  Check('N9 el nombre nuevo ya esta escrito (RENAME-021): se niega sin compilar antes el proyecto (que no compila: no ' +
      'hay RENAME-045)', JLeido['applicable'].No and Alguno(JLeido['blockers'].Textos, function(const X: string): Boolean
begin
  Result := Es(X, SR_RENAME_COLLISION_FMT);
end) and not Es(R, SN_RENAME_SIN_COMPILAR_FMT) and not JLeido.Trae('compilerChecked'),
  Dice([Junta(Ids(R)), JLeido['compilerChecked'].Txt]));
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total', 'preview');
  Check('N9 ...y con un nombre libre si se le pregunta: el proyecto no compila, y lo dice (RENAME-045)',
    JLeido['applicable'].Si and JLeido['compilerChecked'].No and Es(R, SN_RENAME_SIN_COMPILAR_FMT),
    Dice([Junta(Ids(R)), Copy(R, 1, 300)]));
  // N10: ...y las dudas del motor se quedan sin preguntar al compilador, y se dice
  B := Proyecto('barata_y_dudas', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UX in ''UX.pas''', '', '  Writeln(Suma(1, 2) + X1);']), 'App/UA.pas', Ua2, 'App/UX.pas', Format(UNI, ['UX', '''
    type
      TX = class
        function Suma: Integer;
      end;
    function X1: Integer;
    ''', '''
    uses UA;
    function TX.Suma: Integer;
    begin
      Result := 0;
    end;
    function X1: Integer;
    begin
      Result := Suma(1, 2);
    end;
    '''])]);
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Otra', 'preview');
  var Dudas := LosQue(JLeido['blockers'].Textos, function(const X: string): Boolean
begin
  Result := Es(X, SR_RENAME_HOMONYMS_FMT) or Es(X, SR_RENAME_UNVERIFIED_FMT);
end);
  Check('N10 una negativa sin compilar y dudas del motor: las dos niegan, y RENAME-048 dice que al compilador no se le ' +
      'pregunto', JLeido['applicable'].No and Alguno(JLeido['blockers'].Textos, function(const X: string): Boolean
begin
  Result := Es(X, SR_RENAME_COLLISION_FMT);
end) and (Dudas <> nil) and Es(R, SN_RENAME_COMPILADOR_SIN_PREGUNTAR) and not Es(R, SN_RENAME_RESUELTOS_FMT),
  Dice([Junta(Ids(R)), JLeido['blockers'].Txt]));
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total', 'preview');
  Check('N10 ...y con un nombre libre el compilador las resuelve (RENAME-046), sin RENAME-048', JLeido['applicable'].Si and
    Es(R, SN_RENAME_RESUELTOS_FMT) and not Es(R, SN_RENAME_COMPILADOR_SIN_PREGUNTAR),
    Dice([Junta(Ids(R)), JLeido['blockers'].Txt]));
  // N11: N5, y el proyecto del rename llega a la unidad compartida por su search path
  B := Proyecto('grupo_sp', ['Comun/UShared.pas', Format(UNI, ['UShared', 'function Dame: Integer;', '''
    uses UConfig;
    function Dame: Integer;
    begin
      Result := Valor * 10;
    end;
    ''']), 'Uno/UConfig.pas', Format(UNI, ['UConfig', 'function Valor: Integer;', '''
    function Valor: Integer;
    begin
      Result := 1;
    end;
    ''']), 'Dos/UConfig.pas', Format(UNI, ['UConfig', 'function Valor: Integer;', '''
    function Valor: Integer;
    begin
      Result := 2;
    end;
    ''']), 'Uno/P1.dpr', Format(PROG, ['P1', 'UShared,'#10'  UConfig in ''UConfig.pas''', '', '  Writeln(Dame);']), 'Dos/P2.dpr', Format(PROG, ['P2', 'UShared in ''..\Comun\UShared.pas'','#10'  UConfig in ''UConfig.pas''', '', '  Writeln(Dame);'])], ['Uno/P1.dpr|..\Comun', 'Dos/P2.dpr']);
  EscribeElGrupo(B, 'Los2.groupproj', ['Uno/P1.dpr', 'Dos/P2.dpr']);
  Renombra(B, 'Uno/UConfig.pas', 'function Valor', 'Valor', 'Cifra');
  Check('N11 un fichero que trae el compilador (la unidad compartida, por el search path): el otro proyecto que lo ' +
      'compila tambien, lo que le rompe se dice, y de la linea que cambia no se dice que se queda (RENAME-024)',
    JLeido['applied'].Si and LeeUno(B, 'Comun/UShared.pas').Contains('Cifra * 10') and
    LoDelOtro and
    not Es(R, SN_RENAME_HOMONIMOS_DE_SU_PROYECTO_FMT), Dice([JLeido['compilerFindings'].Txt, JLeido['warnings'].Txt, Copy(R, 1, 400)]));
  // N12: un campo que se llama como una rutina de la RTL
  B := Proyecto('campo_rtl', ['App/P.dpr', Format(PROG, ['P', 'System.SysUtils,'#10'  UCR in ''UCR.pas''', 'var'#10'  C: TC1;'#10, '  C := TC1.Create;'#10'  C.Pon;'#10'  Writeln(C.Lee > 0, '' '', Sello > 0);']), 'App/UCR.pas', Format(UNI, ['UCR', '''
    uses
      System.SysUtils;
    type
      TC1 = class
      private
        Now: TDateTime;
      public
        procedure Pon;
        function Lee: TDateTime;
      end;
    function Sello: TDateTime;
    ''', '''
    procedure TC1.Pon;
    begin
      Now := 5;
    end;
    function TC1.Lee: TDateTime;
    begin
      Result := Now;
    end;
    function Sello: TDateTime;
    begin
      Result := Now;
    end;
    '''])]);
  Renombra(B, 'App/UCR.pas', '    Now: TDateTime;', 'Now', 'Momento');
  U := LeeUno(B, 'App/UCR.pas');
  Check('N12 un campo que se llama como una rutina de la RTL: cambian el campo y sus dos usos, el de la RTL se queda, y ' +
      'compila', JLeido['applied'].Si and (Veces('Momento', U) = 3) and
    U.Contains('function Sello: TDateTime;'#10'begin'#10'  Result := Now;') and
    (Sale(B) = 'TRUE TRUE'), Dice([Cola(U, 260), Copy(R, 1, 300)]));
  // N13: una local de una unidad suelta, con un proyecto al lado que no compila
  B := Proyecto('suelta_local', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas''', '', '  Writeln(Suma(1, 2));']), 'App/UA.pas', UA.Replace('  Result := A + B;', '  EstoNoExiste(1);'#10'  Result := A + B;'), 'App/sub/ULibre.pas', Format(UNI, ['ULibre', 'function Tres(N: Integer): Integer;', '''
    function Tres(N: Integer): Integer;
    var
      Aux: Integer;
    begin
      Aux := N * 3;
      Result := Aux;
    end;
    '''])]);
  Renombra(B, 'App/sub/ULibre.pas', 'Aux: Integer', 'Aux', 'Tmp');
  Check('N13 una local de una unidad que ningun proyecto compila: aplicada, sin compilar el proyecto de al lado (que no ' +
      'compila: no hay RENAME-045)', JLeido['applied'].Si and (Veces('Tmp', LeeUno(B, 'App/sub/ULibre.pas')) = 3) and
    not Es(R, SN_RENAME_SIN_COMPILAR_FMT), Copy(R, 1, 400));
  // N14: un tocayo que solo compila otro proyecto del grupo
  B := Proyecto('grupo_nc', ['Uno/P1.dpr', Format(PROG, ['P1', 'UConfig in ''UConfig.pas''', '', '  Writeln(Valor);']), 'Uno/UConfig.pas', Format(UNI, ['UConfig', 'function Valor: Integer;', '''
    function Valor: Integer;
    begin
      Result := 1;
    end;
    ''']), 'Uno/Sub/P3.dpr', Format(PROG, ['P3', 'UB3 in ''UB3.pas''', '', '  Writeln(Cuenta);']), 'Uno/Sub/lib3/UA3.pas', Format(UNI, ['UA3', '''
    type
      TCfg = class
      public
        Valor: Integer;
      end;
    ''', '']), 'Uno/Sub/UB3.pas', Format(UNI, ['UB3', 'function Cuenta: Integer;', '''
    uses UA3;
    function Cuenta: Integer;
    var
      C: TCfg;
    begin
      C := TCfg.Create;
      C.Valor := 7;
      Result := C.Valor;
    end;
    '''])], ['Uno/P1.dpr', 'Uno/Sub/P3.dpr|lib3']);
  EscribeElGrupo(B, 'Los2.groupproj', ['Uno/P1.dpr', 'Uno/Sub/P3.dpr']);
  Renombra(B, 'Uno/UConfig.pas', 'function Valor', 'Valor', 'Cifra');
  Check('N14 un miembro del mismo nombre en un fichero que solo compila otro proyecto del grupo no niega: lo juzga su motor',
    JLeido['applied'].Si and (Veces('C.Valor', LeeUno(B, 'Uno/Sub/UB3.pas')) = 2) and
    (Sale(B, 'Uno/P1.dpr') = '1'), Copy(R, 1, 500));
  // N15: de que rutina es una local, tras una con un begin en cada rama de un IFDEF y un tipo
  var Ulost := '''
    unit ULost;
    interface
    procedure A;
    procedure B;
    procedure C;
    implementation
    procedure A;
    begin
    {$IFDEF MSWINDOWS}
      if ParamCount > 0 then
      begin
    {$ELSE}
      if ParamCount > 1 then
      begin
    {$ENDIF}
        Writeln('a');
      end;
    end;
    type
      TLocal = class(TObject)
      private
        FX: Integer;
      end;
    procedure B;
    var
      Cuenta: Integer;
    begin
      Cuenta := 1;
      Writeln(Cuenta);
    end;
    procedure C;
    var
      Cuenta: string;
    begin
      Cuenta := 'c';
      Writeln(Cuenta);
    end;
    end.

    ''';
  B := Proyecto('ramas', ['App/P.dpr', Format(PROG, ['P', 'ULost in ''ULost.pas''', '', '  A;'#10'  B;'#10'  C;']),
    'App/ULost.pas', Ulost]);
  Renombra(B, 'App/ULost.pas', '  Cuenta: Integer;', 'Cuenta', 'Numero');
  var En := JLeido['localTo'];
  var Ini := Veces(#10, Copy(Ulost, 1, Ulost.IndexOf('procedure B;'#10'var'))) + 1;
  Check('N15 la local de una rutina, detras de otra con un begin en cada rama de un IFDEF y de un tipo: es de la suya, ' +
      'y la tocaya se queda', JLeido['applied'].Si and
    (En['fromLine'].Num = Ini) and (En['toLine'].Num = Ini + 6) and
    (Veces('Numero', LeeUno(B, 'App/ULost.pas')) = 3), Dice([En.Txt, Ini, Copy(R, 1, 400)]));
  // N16: un alias de un tipo de la RTL; y con otro alias del mismo nombre en otra unidad
  B := Proyecto('alias', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas''', '', '  Writeln(Dame(7));']), 'App/UA.pas',
    Alias('UA', 'Dame')]);
  Renombra(B, 'App/UA.pas', '  TIdent = ', 'TIdent', 'TClave');
  Check('N16 un alias de un tipo de la RTL: cambian su declaracion y sus cinco usos, y compila', JLeido['applied'].Si and
    (Veces('TClave', LeeUno(B, 'App/UA.pas')) = 6) and (Sale(B) = '7'),
    Dice([Cola(LeeUno(B, 'App/UA.pas'), 200), Copy(R, 1, 400)]));
  B := Proyecto('alias2', ['App/P.dpr', Format(PROG,
    ['P', 'UA in ''UA.pas'','#10'  UB in ''UB.pas''', '', '  Writeln(Dame(7), Toma(8));']), 'App/UA.pas', Alias('UA', 'Dame'),
    'App/UB.pas', Alias('UB', 'Toma')]);
  Renombra(B, 'App/UA.pas', '  TIdent = ', 'TIdent', 'TClave');
  Check('N16 ...con otro alias del mismo nombre y del mismo tipo en otra unidad: negado (RENAME-017), sin escribir nada',
    JLeido['applied'].No and Alguno(JLeido['blockers'].Textos, function(const X: string): Boolean
begin
  Result := Es(X, SR_RENAME_HOMONYMS_FMT);
end) and (Veces('TIdent', LeeUno(B, 'App/UA.pas')) = 6) and (Veces('TIdent', LeeUno(B, 'App/UB.pas')) = 6),
  Dice([JLeido['applied'].Txt, JLeido['blockers'].Txt]));
  // N17: un form suelto, con un proyecto al lado que no compila
  B := Proyecto('form_suelto', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas''', '', '  Writeln(Suma(1, 2));']), 'App/UA.pas', UA.Replace('  Result := A + B;', '  EstoNoExiste(1);'#10'  Result := A + B;'), 'App/sub/UFormLibre.pas', '''
    unit UFormLibre;
    interface
    uses
      Vcl.Forms;
    type
      TFormLibre = class(TForm)
      end;
    var
      FormLibre: TFormLibre;
    implementation
    {$R *.dfm}
    end.

    ''', 'App/sub/UFormLibre.dfm', '''
    object FormLibre: TFormLibre
      Left = 0
      Top = 0
      Caption = 'Libre'
    end

    ''']);
  Renombra(B, 'App/sub/UFormLibre.pas', '  TFormLibre = class', 'TFormLibre', 'TFormOtro');
  Check('N17 la clase de un form suelto: aplicada con su form, sin compilar el proyecto de al lado (que no compila: no ' +
      'hay RENAME-045)', JLeido['applied'].Si and
    LeeUno(B, 'App/sub/UFormLibre.dfm').StartsWith('object FormOtro: TFormOtro') and Es(R, SN_RENAME_SIN_PROYECTO_FMT) and
    not Es(R, SN_RENAME_SIN_COMPILAR_FMT), Copy(R, 1, 500));
  // N18: una clase con otra del mismo nombre en otra unidad, las dos con sus metodos (la generica, sin un TPar<string>.Create:
  // de ese uso el indice no dice nada, y se niega con razon)
  B := Proyecto('homonimas', ['App/P.dpr', Format(PROG,
    ['P', 'UHA in ''UHA.pas'','#10'  Otra.UHB in ''Otra.UHB.pas''', '', '  Writeln(Prueba1, Prueba2);']), 'App/UHA.pas',
    Par('UHA', 1), 'App/Otra.UHB.pas', Par('Otra.UHB', 2)]);
  var Otra := LeeUno(B, 'App/Otra.UHB.pas');
  var Filas1: TArray<TArray<string>> := [
    ['una generica', '  TPar<T> = class', 'TPar', 'TDuo'],
    ['una clase', '  TSolo = class', 'TSolo', 'TUna']];
  for var Fila in Filas1 do
  begin
    Que := Fila[0];
    Aguja := Fila[1];
    var Viejo := Fila[2];
    Nuevo := Fila[3];
    Renombra(B, 'App/UHA.pas', Aguja, Viejo, Nuevo);
    U := LeeUno(B, 'App/UHA.pas');
    Check(Format('N18 %s con otra del mismo nombre en otra unidad, las dos con sus metodos: cambia la suya (tres ' +
        'sitios), la otra se queda, y compila', [Que]), JLeido['applied'].Si and (Veces(Nuevo, U) = 3) and
      not U.Contains(Viejo) and (LeeUno(B, 'App/Otra.UHB.pas') = Otra) and
      (Sale(B) = '1122'), Dice([JLeido['blockers'].Txt, Copy(R, 1, 400)]));
  end;
  // N19: las dos homonimas, nombradas con su unidad delante (UHA.TPieza, Otra.UHB.TPieza)
  var Uusa := Format(UNI, ['UUsa', '''
    uses
      System.Generics.Collections, UHA, Otra.UHB;
    type
      THija = class(UHA.TPieza)
      end;
      TVarias = array of Otra.UHB.TPieza;
    var
      A: UHA.TPieza;
      B: Otra.UHB.TPieza;
      L: TList<UHA.TPieza>;
    function Cuenta(X: TObject): Integer;
    ''', '''
    function Cuenta(X: TObject): Integer;
    begin
      if X is UHA.TPieza then
        Result := UHA.TPieza(X).Dice
      else if X is Otra.UHB.TPieza then
        Result := (X as Otra . UHB . TPieza).Dice
      else
        Result := 0;
    end;
    initialization
      A := UHA.TPieza.Create;
      B := Otra.UHB.TPieza.Create;
    ''']);
  var Umas := Format(UNI, ['UMas', '''
    uses
      UHA, Otra.UHB;
    var
      M: UHA.TPieza;
      N: Otra.UHB.TPieza;
    ''', '']);
  var LosQue2: TArray<string> := ['la de una unidad', 'la de una unidad con punto'];
  var LosUnidad2: TArray<string> := ['UHA', 'Otra.UHB'];
  var LosSuyas2: TArray<Integer> := [6, 5];
  var LosAjenas2: TArray<Integer> := [5, 6];
  for var N2 := 0 to 1 do
  begin
    Que := LosQue2[N2];
    var Unidad := LosUnidad2[N2];
    var Suyas := LosSuyas2[N2];
    var Ajenas := LosAjenas2[N2];
    B := Proyecto('calificadas_' + Unidad.Replace('.', '_'), ['App/P.dpr', Format(PROG, ['P', '''
      UHA in 'UHA.pas',
        Otra.UHB in 'Otra.UHB.pas',
        UUsa in 'UUsa.pas',
        UMas
      ''', '', '  Writeln(Cuenta(A), Cuenta(B), Cuenta(THija.Create));']), 'App/UHA.pas', Pza('UHA', 1), 'App/Otra.UHB.pas', Pza('Otra.UHB', 2), 'App/UUsa.pas', Uusa, 'Lib/UMas.pas', Umas], ['App/P.dpr|..\Lib']);
    Renombra(B, Format('App/%s.pas', [Unidad]), '  TPieza = class', 'TPieza', 'TFicha');
    U := LeeUno(B, 'App/UUsa.pas');
    var M := LeeUno(B, 'Lib/UMas.pas');
    Check(Format('N19 %s, nombrada con su unidad delante, y otra del mismo nombre: cambian sus usos (tambien en lo que ' +
        'se alcanza por el search path), la otra se queda, y compila', [Que]), JLeido['applied'].Si and
      (Veces('TFicha', U) = Suyas) and (Veces('TPieza', U) = Ajenas) and (Veces('TFicha', M) = 1) and
      (Veces('TPieza', M) = 1) and M.Contains(Unidad + '.TFicha') and
      (Sale(B, 'App/P.dpr', ['..\Lib']) = '121'),
      Dice([JLeido['blockers'].Txt, U, M, Copy(R, 1, 600)]));
  end;
  // ...y el nombre de delante no se toma por el suyo: una variable que se llama como su campo
  var Ureg := Format(UNI, ['UReg', '''
    type
      TReg = record
        Valor: Integer;
      end;
    var
      Valor: TReg;
    ''', '']);
  var Filas3: TArray<TArray<string>> := [
    ['la variable', '  Valor: TReg;', 'Cosa.Valor'],
    ['el campo', '    Valor: Integer;', 'Valor.Cosa']];
  for var Fila in Filas3 do
  begin
    Que := Fila[0];
    Aguja := Fila[1];
    var Queda := Fila[2];
    B := Proyecto('como_su_campo_' + Queda.Replace('.', '_'),
      ['App/P.dpr', Format(PROG, ['P', 'UReg in ''UReg.pas''', '', '  Valor.Valor := 7;'#10'  Writeln(Valor.Valor);']),
      'App/UReg.pas', Ureg]);
    Antes := LeeUno(B, 'App/P.dpr');
    Renombra(B, 'App/UReg.pas', Aguja, 'Valor', 'Cosa');
    P := LeeUno(B, 'App/P.dpr');
    Check(Format('N19 %s de Valor.Valor, que se llaman igual: cambia lo suyo y nada mas, o se niega sin escribir', [Que]),
      (if JLeido['applied'].Algo then (Veces(Queda, P) = 2) and
      (Sale(B) = '7') else (P = Antes)),
      Dice([JLeido['blockers'].Txt, P, Copy(R, 1, 400)]));
  end;
  // N20: variables en linea que se llaman como el campo
  var Ucaja := Format(UNI, ['UCaja', '''
    type
      TCaja = class
      public
        Partes: Integer;
        function Suma: Integer;
      end;
    ''', '''
    function TCaja.Suma: Integer;
    begin
      Result := Partes;
      begin
        var Partes := 5;
        Result := Result + Partes;
      end;
      Result := Result + Partes;
    end;
    ''']);
  var Uinl := Format(UNI, ['UInl', 'uses'#10'  System.SysUtils, UCaja;'#10 +
    string.Join('', CadaNumero(1, 5, function(K: Integer): string
begin
  Result := Format('procedure Usa%d(C: TCaja);'#10, [K]);
end)), Usa(1, '  var Partes := 3;'#10'  Write(Partes, C.Partes);') + Usa(2, '''
      var Otra, Partes: Integer;
      Otra := 1;
      Partes := Otra;
      Write(Partes, C.Partes);
    ''') + Usa(3, '  for var Partes in [1, 2] do'#10'    Write(Partes, C.Partes);') + Usa(4, '  const Partes = 7;'#10'  Write(Partes, C.Partes);') + Usa(5, '''
      var P: TProc := procedure begin var Partes := 9; Write(Partes, C.Partes); end;
      P();
      with C do
        Writeln(Partes);
    ''')]);
  B := Proyecto('en_linea', ['App/P.dpr', Format(PROG, ['P', 'UCaja in ''UCaja.pas'','#10'  UInl in ''UInl.pas''', '', '''
      var K := TCaja.Create;
      K.Partes := 1;
      Usa1(K);
      Usa2(K);
      Usa3(K);
      Usa4(K);
      Usa5(K);
      Writeln(K.Suma);
    ''']), 'App/UCaja.pas', Ucaja, 'App/UInl.pas', Uinl]);
  Antes := Sale(B);
  Renombra(B, 'App/UCaja.pas', '    Partes: Integer', 'Partes', 'Trozos');
  var C := LeeUno(B, 'App/UCaja.pas');
  U := LeeUno(B, 'App/UInl.pas');
  Check('N20 un campo con variables en linea de su nombre (en otra unidad, y una que lo tapa en su clase): cambian el ' +
      'campo y sus usos, ellas se quedan, y escribe lo mismo', JLeido['applied'].Si and (Veces('Trozos', C) = 3) and
    (Veces('Partes', C) = 2) and (Veces('C.Trozos', U) = 5) and not U.Contains('C.Partes') and
    U.Contains('Writeln(Trozos)') and (Veces('Partes', U) = 11) and Antes.StartsWith('311') and
    (Sale(B) = Antes), Dice([JLeido['blockers'].Txt, Antes, C, U, Copy(R, 1, 400)]));
  B := Proyecto('en_linea_constante', ['App/P.dpr', Format(PROG, ['P', 'UTop in ''UTop.pas'','#10'  UInl in ''UInl.pas''', '', '  Usa;']), 'App/UTop.pas', Format(UNI, ['UTop', 'const'#10'  TOPE = 3;'#10'function Doble(A: Integer = TOPE): Integer;', '''
    function Doble(A: Integer): Integer;
    begin
      Result := A * 2 + TOPE;
    end;
    ''']), 'App/UInl.pas', Format(UNI, ['UInl', 'uses'#10'  UTop;'#10'procedure Usa;', '''
    procedure Usa;
    begin
      Write(TOPE);
      var Tope := 5;
      Writeln(Tope, Doble);
    end;
    '''])]);
  Antes := Sale(B);
  Renombra(B, 'App/UTop.pas', '  TOPE = 3', 'TOPE', 'LIMITE');
  var T := LeeUno(B, 'App/UTop.pas');
  U := LeeUno(B, 'App/UInl.pas');
  Check('N20 ...y una constante, de la que dcc tampoco apunta nada: cambian ella y sus usos, y la variable en linea se queda',
    JLeido['applied'].Si and (Veces('LIMITE', T) = 3) and not T.Contains('TOPE') and U.Contains('Write(LIMITE)') and
    (Veces('Tope', U) = 2) and (Antes = '359') and (Sale(B) = Antes),
    Dice([JLeido['blockers'].Txt, Antes, T, U, Copy(R, 1, 400)]));
  var Ugen := Format(UNI, ['UGen', '''
    type
      TGen<T> = class
      public
        Partes: T;
      end;
    ''', '']);
  B := Proyecto('en_linea_generica', ['App/P.dpr', Format(PROG, ['P', 'UGen in ''UGen.pas''', '', '''
      var G := TGen<Integer>.Create;
      var Partes := 3;
      G.Partes := 4;
      Writeln(Partes, G.Partes);
    ''']), 'App/UGen.pas', Ugen]);
  Antes := LeeUno(B, 'App/P.dpr');
  Renombra(B, 'App/UGen.pas', '    Partes: T', 'Partes', 'Trozos');
  P := LeeUno(B, 'App/P.dpr');
  Check('N20 ...y el campo de una generica por su instancia, junto a una de esas: lo cambia entero o se niega sin escribir',
    (if JLeido['applied'].Algo then (Veces('G.Trozos', P) = 2) and
    (Sale(B) = '34') else (P = Antes) and
    not LeeUno(B, 'App/UGen.pas').Contains('Trozos')), Dice([JLeido['blockers'].Txt, P, Copy(R, 1, 400)]));
  // E1: el metodo de una interfaz, con cuatro tocayos declarados detras
  var Una := '''
      %s = interface
        procedure Ejecuta;
        function Lee: Integer;
        property Valor: Integer read Lee;
      end;

    ''';
  var Uitf := '''
    unit UItf;
    interface
    type

    ''' + string.Join('', Cada(['IUno', 'IDos', 'ITres', 'ICuatro', 'ICinco'], function(N: string): string
begin
  Result := Format(Una, [N]);
end)) + '''
    procedure Usa(const A: IUno; const E: ICinco);
    implementation
    procedure Usa(const A: IUno; const E: ICinco);
    begin
      A.Ejecuta;
      Writeln(A.Valor);
      E.Ejecuta;
      Writeln(E.Valor);
    end;
    end.

    ''';
  B := Proyecto('interfaces', ['App/P.dpr', Format(PROG, ['P', 'UItf in ''UItf.pas''', '', '  Usa(nil, nil);']),
    'App/UItf.pas', Uitf]);
  var F := B + '\App\UItf.pas';
  var Filas4: TArray<TArray<string>> := [
    ['el metodo', '    procedure Ejecuta;', 'Ejecuta'],
    ['la propiedad', '    property Valor', 'Valor']];
  for var Fila in Filas4 do
  begin
    Que := Fila[0];
    Aguja := Fila[1];
    Ident := Fila[2];
    Donde := Sitio(Uitf, Aguja, Ident);
    D := TJson.De(Motor('delphi_definition', ['path', F, 'line', Donde.X, 'character', Donde.Y]));
    Check(Format('E1 %s de la PRIMERA de cinco interfaces que declaran uno igual: definition da su linea', [Que]),
      (D['line'].Num = Donde.X + 1) and (D['name'].Txt = Ident), D.Txt);
  end;
  // E2: hover de un metodo con la cabecera en dos lineas
  var Uhov := '''
    unit UHov;
    interface
    uses
      System.SysUtils;
    type
      TCaja = class
        function Saca(Cual: Integer;
          Fuerza: Boolean): string;
      end;
    procedure Usa(C: TCaja);
    implementation
    function TCaja.Saca(Cual: Integer;
      Fuerza: Boolean): string;
    begin
      Result := IntToStr(Cual);
    end;
    procedure Usa(C: TCaja);
    begin
      Writeln(C.Saca(6, True));
    end;
    end.

    ''';
  B := Proyecto('cabecera', ['App/P.dpr', Format(PROG, ['P', 'UHov in ''UHov.pas''', '', '  Usa(nil);']), 'App/UHov.pas',
    Uhov]);
  Donde := Sitio(Uhov, 'C.Saca(6', 'Saca');
  var H := Motor('delphi_hover', ['path', B + '\App\UHov.pas', 'line', Donde.X, 'character', Donde.Y]);
  // (y la linea, la del nombre: decia la segunda, donde el motor enlaza - la matriz del motor, esa noche -)
  Check('E2 hover de la llamada a un metodo con la cabecera en dos lineas: su firma entera, en la linea de su nombre, ' +
      'sin LSP-067', H.Contains('Fuerza: Boolean): string') and not Es(H, SN_HOVER_DE_OTRA_DECLARACION_FMT) and
    H.StartsWith(Format('UHov.pas:%d ', [Sitio(Uhov, 'function TCaja.Saca', 'Saca').X + 1])), Copy(H, 1, 400));
  // E3: definition de una rutina con un tipo que falta
  var Uerr := '''
    unit UErr;
    interface
    uses
      System.SysUtils;
    procedure Llama;
    implementation
    procedure Pinta(Cual: TNoHay);
    begin
    end;
    function Mide(Cuanto: Integer): TNoHay;
    begin
    end;
    procedure Llama;
    begin
      Pinta(nil);
      Mide(1);
    end;
    end.

    ''';
  B := Proyecto('sin_tipo', ['App/P.dpr', Format(PROG, ['P', 'UErr in ''UErr.pas''', '', '  Llama;']), 'App/UErr.pas', Uerr]);
  F := B + '\App\UErr.pas';
  var Filas5: TArray<TArray<string>> := [
    ['un parametro', '  Pinta(nil);', 'Pinta', 'procedure Pinta('],
    ['un resultado', '  Mide(1);', 'Mide', 'function Mide(']];
  for var Fila in Filas5 do
  begin
    Que := Fila[0];
    Aguja := Fila[1];
    Ident := Fila[2];
    var Cabecera := Fila[3];
    Donde := Sitio(Uerr, Aguja, Ident);
    D := TJson.De(Motor('delphi_definition', ['path', F, 'line', Donde.X, 'character', Donde.Y]));
    Check(Format('E3 definition desde el uso de una rutina con %s de un tipo que falta: su cabecera', [Que]),
      D['line'].Num = Sitio(Uerr, Cabecera, Ident).X + 1, D.Txt);
  end;
  // N21: el alias homonimo de una unidad de fachada
  var Fua := Format(UNI, ['UA', '''
    type
      TPieza = class
        function Vale: Integer;
      end;
    ''', '''
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    ''']);
  var Fuc := Format(UNI, ['UC', '''
    uses UB;
    type
      THija = class(TPieza)
        F: TPieza;
      end;
    function Cuenta(P: TPieza): Integer;
    ''', '''
    function Cuenta(P: TPieza): Integer;
    var
      X: TPieza;
      Y: UB.TPieza;
    begin
      X := TPieza.Create;
      Y := UB.TPieza(X);
      Result := Y.Vale + Ord(P is TPieza);
      X.Free;
    end;
    ''']);
  var Fud := Format(UNI, ['UD', '''
    uses UB;
    type
      TPieza = UB.TPieza;
    var
      Z: TPieza;
    ''', '']);
  var Usan := '''
    UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas',
      UD in 'UD.pas'
    ''';
  var LosQue6: TArray<string> := ['el alias', 'la clase de detras', '(guarda) una clase que hereda de su homonima'];
  var LosNombre6: TArray<string> := ['fachada_alias', 'fachada_clase', 'fachada_hereda'];
  var LosUb6: TArray<string> := ['TPieza = // la de UA'#10'    UA.TPieza;', 'TPieza = UA.TPieza;',
    'TPieza = class(UA.TPieza)'#10'  end;'];
  var LosEn6: TArray<string> := ['UB', 'UA', 'UB'];
  var LosCambian6: TArray<TJson> := [Dic(['UA', 0, 'UB', 1, 'UC', 9, 'UD', 1, 'P', 1]),
    Dic(['UA', 2, 'UB', 1, 'UC', 0, 'UD', 0, 'P', 2]), Dic(['UA', 0, 'UB', 1, 'UC', 9, 'UD', 1, 'P', 1])];
  var LosDijo6: TArray<string> := ['15', '15', '15'];
  for var N6 := 0 to 2 do
  begin
    Que := LosQue6[N6];
    Nombre := LosNombre6[N6];
    var Ub := LosUb6[N6];
    var Desde := LosEn6[N6];
    var Tocan := LosCambian6[N6];
    var Dijo := LosDijo6[N6];
    B := Proyecto(Nombre, ['App/P.dpr', Format(PROG,
      ['P', Usan, 'var'#10'  A: UA.TPieza;'#10, '  A := UA.TPieza.Create;'#10'  Writeln(A.Vale + Cuenta(UB.TPieza.Create));']),
      'App/UA.pas', Fua, 'App/UB.pas', Format(UNI, ['UB', 'uses UA;'#10'type'#10'  ' + Ub, '']), 'App/UC.pas', Fuc,
      'App/UD.pas', Fud]);
    Antes := Sale(B);
    Renombra(B, Format('App/%s.pas', [Desde]), '  TPieza =', 'TPieza', 'TFicha');
    var Hay := DicDe(Tocan.Textos, function(Cual: string): string
      begin
        Result := Veces('TFicha', LeeUno(B, Format('App/%s.%s', [Cual, IfThen(Cual = 'P', 'dpr', 'pas')]))).ToString;
      end);
    var Bien := True;
    for var Cual in Tocan.Textos do
      Bien := Bien and (Hay[Cual].Txt = Tocan[Cual].Txt);
    Check(Format('N21 %s, en una fachada con otra detras: cambian los suyos y nada mas, y compila y escribe lo mismo', [Que]),
      (Antes = Dijo) and JLeido['applied'].Si and JLeido['compilerChecked'].Si and Bien and
      (Sale(B) = Dijo),
      Dice([Antes, Hay.Txt, JLeido['blockers'].Txt, Copy(R, 1, 600)]));
  end;
  B := Proyecto('fachada_rtl', ['App/P.dpr', Format(PROG, ['P', 'UB in ''UB.pas'','#10'  UC in ''UC.pas'','#10'  UX in ''UX.pas''', '', '  Writeln(Cuenta);']), 'App/UX.pas', Format(UNI, ['UX', 'uses System.Classes;'#10'procedure Llena(L: TStringList);', '''
    procedure Llena(L: TStringList);
    var
      M: TStringList;
    begin
      M := TStringList.Create;
      M.Free;
    end;
    ''']), 'App/UB.pas', Format(UNI, ['UB', 'uses System.Classes;'#10'type'#10'  TStringList = System.Classes.TStringList;', '']), 'App/UC.pas', Format(UNI, ['UC', 'uses UB;'#10'function Cuenta: Integer;', '''
    function Cuenta: Integer;
    var
      L: TStringList;
    begin
      L := TStringList.Create;
      L.Add('a');
      Result := L.Count;
      L.Free;
    end;
    '''])]);
  Renombra(B, 'App/UB.pas', '  TStringList =', 'TStringList', 'TLineas');
  Check('N21 ...y el alias de un tipo de Delphi con su mismo nombre: cambian el alias y sus dos usos, lo que usa el de ' +
      'Delphi se queda, y compila', JLeido['applied'].Si and
    (Veces('TLineas = System.Classes.TStringList;', LeeUno(B, 'App/UB.pas')) = 1) and
    not LeeUno(B, 'App/UX.pas').Contains('TLineas') and (Veces('TLineas', LeeUno(B, 'App/UC.pas')) = 2) and
    (Sale(B) = '1'),
    Dice([JLeido['blockers'].Txt, LeeUno(B, 'App/UC.pas'), Copy(R, 1, 600)]));
  // ...con una directiva que elige, y el de una rutina, que tapa al TPieza de otra unidad
  var Fuz := Format(UNI, ['UZ', '''
    type
      TPieza = class
        class function Vale: Integer;
      end;
    ''', '''
    class function TPieza.Vale: Integer;
    begin
      Result := 9;
    end;
    ''']);
  var Ful := Format(UNI, ['UL', 'uses UA, UZ;'#10'function Cuenta: Integer;', '''
    function Cuenta: Integer;
    type
      TPieza = UA.TPieza;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale * 10 + TPieza.Vale;
      X.Free;
    end;
    ''']);
  var Fua2 := Fua.Replace('    function Vale', '    class function Vale').Replace('function TPieza.Vale',
    'class function TPieza.Vale');
  var Fub2 := Format(UNI, ['UB', 'uses UA;'#10'type'#10'  TPieza = {$IFDEF NADIE}Integer{$ELSE}UA.TPieza{$ENDIF};', '']);
  var Fuc2 := Format(UNI, ['UC', 'uses UB;'#10'function Cuenta: Integer;', '''
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale * 11;
      X.Free;
    end;
    ''']);
  var LosQue7: TArray<string> := ['con una directiva en medio, el alias', 'con una directiva en medio, la clase',
    'local de una rutina, el alias', 'local de una rutina, la clase'];
  var LosNombre7: TArray<string> := ['fachada_directiva_a', 'fachada_directiva_c', 'fachada_local_a', 'fachada_local_c'];
  var LosMas_7: TArray<TArray<string>> := [['App/UB.pas', Fub2, 'App/UC.pas', Fuc2], ['App/UB.pas', Fub2, 'App/UC.pas', Fuc2],
    ['App/UZ.pas', Fuz, 'App/UL.pas', Ful], ['App/UZ.pas', Fuz, 'App/UL.pas', Ful]];
  var LosUsan7: TArray<string> := ['UB in ''UB.pas'','#10'  UC in ''UC.pas''', 'UB in ''UB.pas'','#10'  UC in ''UC.pas''',
    'UZ in ''UZ.pas'','#10'  UL in ''UL.pas''', 'UZ in ''UZ.pas'','#10'  UL in ''UL.pas'''];
  var LosEn7: TArray<string> := ['UB', 'UA', 'UL', 'UA'];
  var LosU7: TArray<string> := ['UC', 'UC', 'UL', 'UL'];
  var LosSuyos7: TArray<Integer> := [2, 0, 4, 1];
  for var N7 := 0 to 3 do
  begin
    Que := LosQue7[N7];
    Nombre := LosNombre7[N7];
    var Mas_ := LosMas_7[N7];
    var Usan7 := LosUsan7[N7];
    var Desde := LosEn7[N7];
    var Suya := LosU7[N7];
    var Suyos := LosSuyos7[N7];
    B := Proyecto(Nombre, Mas_ + ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas'','#10'  ' + Usan7, '', '  Writeln(Cuenta);']), 'App/UA.pas', Fua2]);
    Antes := Sale(B);
    Renombra(B, Format('App/%s.pas', [Desde]), '  TPieza =', 'TPieza', 'TFicha');
    Check(Format('N21 %s: cambian los suyos y nada mas, compila y escribe lo mismo', [Que]), (Antes = '77') and
      JLeido['applied'].Si and JLeido['compilerChecked'].Si and
      (Veces('TFicha', LeeUno(B, Format('App/%s.pas', [Suya]))) = Suyos) and
      (Sale(B) = '77'),
      Dice([Antes, JLeido['blockers'].Txt, LeeUno(B, Format('App/%s.pas', [Suya])), Copy(R, 1, 600)]));
  end;
  // ...y en un grupo, donde solo un proyecto compila la fachada: del alias habla el motor de ESE
  B := Proyecto('fachada_grupo', ['Comun/UA.pas', Fua, 'Comun/UB.pas',
    Format(UNI, ['UB', 'uses UA;'#10'type'#10'  TPieza = UA.TPieza;', '']), 'Uno/UC.pas',
    Format(UNI, ['UC', 'function Cuenta: Integer;', Format(USA_CUENTA, ['UB'])]), 'Dos/UD.pas',
    Format(UNI, ['UD', 'function Cuenta: Integer;', Format(USA_CUENTA, ['UA'])]), 'Uno/P1.dpr',
    Format(PROG, ['P1', 'UA in ''..\Comun\UA.pas'','#10'  UB in ''..\Comun\UB.pas'','#10'  UC in ''UC.pas''', '',
    '  Writeln(Cuenta);']), 'Dos/P2.dpr', Format(PROG,
    ['P2', 'UA in ''..\Comun\UA.pas'','#10'  UD in ''UD.pas''', '', '  Writeln(Cuenta);'])],
    ['Uno/P1.dpr', 'Dos/P2.dpr']);
  EscribeElGrupo(B, 'Los2.groupproj', ['Uno/P1.dpr', 'Dos/P2.dpr']);
  Renombra(B, 'Comun/UA.pas', '  TPieza =', 'TPieza', 'TFicha');
  Check('N21 la clase, en un grupo donde solo un proyecto usa la fachada: cambian los suyos en los dos, y los dos compilan',
    JLeido['applied'].Si and (Veces('TFicha', LeeUno(B, 'Uno/UC.pas')) = 0) and
    (Veces('TFicha', LeeUno(B, 'Dos/UD.pas')) = 2) and (Sale(B, 'Uno/P1.dpr') = '7') and
    (Sale(B, 'Dos/P2.dpr') = '7'),
    Dice([JLeido['blockers'].Txt, LeeUno(B, 'Uno/UC.pas'), Copy(R, 1, 600)]));
  // E7: lo que E6 no puede estropear
  var Uno := Format(UNI, ['UNodo', '''
    type
      TNodo = class;
      TEnlace = record
        Sig: TNodo;
      end;
      TNodo = class(TObject) public Hijo: TNodo; function Vale: Integer; end;
    function Cuenta: Integer;
    ''', '''
    function TNodo.Vale: Integer;
    begin
      Result := 4;
    end;
    function Cuenta: Integer;
    var
      N: TNodo;
    begin
      N := TNodo.Create;
      N.Hijo := TNodo.Create;
      Result := N.Vale + N.Hijo.Vale;
    end;
    ''']);
  var Uge := Format(UNI, ['UGen', '''
    type
      TCosa = class
        function Cuenta<T>(const Datos: TArray<T> = nil): Integer;
      end;
    ''', '''
    function TCosa.Cuenta<T>(const Datos: TArray<T>): Integer;
    begin
      Result := Length(Datos) + 4;
    end;
    ''']);
  var LosQue8: TArray<string> := ['una clase con un solo metodo y su forward',
    'un metodo generico con un parametro por defecto, desde su implementacion'];
  var LosNombre8: TArray<string> := ['e7_nodo', 'e7_generico'];
  var LosU8: TArray<string> := ['UNodo', 'UGen'];
  var LosElTexto8: TArray<string> := [Uno, Uge];
  var LosCuerpo8: TArray<string> := ['  Writeln(Cuenta);',
    '  Writeln(TCosa.Create.Cuenta<Integer> + TCosa.Create.Cuenta<string>);'];
  var LosEn8: TArray<TArray<string>> := [['App/UNodo.pas', 'TNodo = class(TObject)', 'TNodo'],
    ['App/UGen.pas', 'function TCosa.Cuenta<T>', 'Cuenta']];
  var LosNuevo8: TArray<string> := ['TRama', 'Total'];
  var LosCambian8: TArray<Integer> := [8, 2];
  for var N8 := 0 to 1 do
  begin
    Que := LosQue8[N8];
    Nombre := LosNombre8[N8];
    var Suya := LosU8[N8];
    var ElTexto := LosElTexto8[N8];
    var Cuerpo := LosCuerpo8[N8];
    var Donde8 := LosEn8[N8];
    Nuevo := LosNuevo8[N8];
    Cambian := LosCambian8[N8];
    B := Proyecto(Nombre, ['App/P.dpr', Format(PROG, ['P', Format('%s in ''%s.pas''', [Suya, Suya]), '', Cuerpo]),
      Format('App/%s.pas', [Suya]), ElTexto]);
    Renombra(B, Donde8[0], Donde8[1], Donde8[2], Nuevo);
    Check(Format('E7 (guarda) %s: cambia entera, y compila', [Que]), JLeido['applied'].Si and
      (Veces(Nuevo, LeeUno(B, Format('App/%s.pas', [Suya]))) = Cambian) and
      (Sale(B) = '8'),
      Dice([JLeido['blockers'].Txt, LeeUno(B, Format('App/%s.pas', [Suya])), Copy(R, 1, 500)]));
  end;
  // E8: un nombre con &
  var Uam := Format(UNI, ['UAmp', '''
    type
      TCosa = class
        &Type: Integer;
        function Doble: Integer;
      end;
    ''', '''
    function TCosa.Doble: Integer;
    begin
      Result := &Type + Self.&Type;
    end;
    ''']);
  B := Proyecto('ampersand', ['App/P.dpr', Format(PROG,
    ['P', 'UAmp in ''UAmp.pas''', 'var'#10'  C: TCosa;'#10,
    '  C := TCosa.Create;'#10'  C.&Type := 3;'#10'  Writeln(C.Doble + C.&Type);']), 'App/UAmp.pas', Uam]);
  Donde := Sitio(Uam, '&Type: Integer', 'Type');
  D := TJson.De(Motor('delphi_definition', ['path', B + '\App\UAmp.pas', 'line', Donde.X, 'character', Donde.Y]));
  Check('E8 definition en la declaracion de un campo &Type: su linea', D['line'].Num = Donde.X + 1, D.Txt);
  Renombra(B, 'App/UAmp.pas', '&Type: Integer', 'Type', 'Clase');
  U := LeeUno(B, 'App/UAmp.pas');
  P := LeeUno(B, 'App/P.dpr');
  Check('E8 ...y se renombra, con sus cuatro usos, y compila', JLeido['applied'].Si and not (U + P).Contains('Type') and
    (Sale(B) = '9'), Dice([JLeido['blockers'].Txt, U, P, Copy(R, 1, 500)]));
  // E6: una propiedad que se llama como su tipo
  var Ues := Format(UNI, ['UEst', '''
    type
      Estado = (Parado, Andando);
      TMotor = class
      private
        FEstado: Estado;
      public
        property Estado: Estado read FEstado write FEstado;
      end;
    ''', '']);
  B := Proyecto('como_su_tipo', ['App/P.dpr', Format(PROG, ['P', 'UEst in ''UEst.pas''', '''
    var
      M: TMotor;
      E: Estado;

    ''', '''
      M := TMotor.Create;
      E := Andando;
      M.Estado := E;
      Writeln(Ord(M.Estado));
    ''']), 'App/UEst.pas', Ues]);
  Donde := Sitio(Ues, '    property Estado', 'Estado');
  D := TJson.De(Motor('delphi_definition', ['path', B + '\App\UEst.pas', 'line', Donde.X, 'character', Donde.Y]));
  Check('E6 definition en el nombre de una propiedad que se llama como su tipo: la propiedad', D['line'].Num = Donde.X + 1,
    D.Txt);
  Renombra(B, 'App/UEst.pas', '    property Estado', 'Estado', 'Marcha');
  P := LeeUno(B, 'App/P.dpr');
  U := LeeUno(B, 'App/UEst.pas');
  Check('E6 ...y el rename desde ahi cambia la propiedad y sus usos, no el tipo, y compila', JLeido['applied'].Si and
    U.Contains('property Marcha: Estado read') and U.Contains('  Estado = (') and (Veces('M.Marcha', P) = 2) and
    P.Contains('  E: Estado;') and (Sale(B) = '1'),
    Dice([JLeido['blockers'].Txt, U, P, Copy(R, 1, 500)]));
  B := Proyecto('como_su_tipo_2', ['App/P.dpr', Format(PROG, ['P', 'UEst in ''UEst.pas''', '''
    var
      M: TMotor;
      E: Estado;

    ''', '''
      M := TMotor.Create;
      E := Andando;
      M.Estado := E;
      Writeln(Ord(M.Estado));
    ''']), 'App/UEst.pas', Ues]);
  Renombra(B, 'App/P.dpr', '  M.Estado', 'Estado', 'Marcha');
  P := LeeUno(B, 'App/P.dpr');
  U := LeeUno(B, 'App/UEst.pas');
  Check('E6 ...y desde un USO de la propiedad, lo mismo', JLeido['applied'].Si and
    U.Contains('property Marcha: Estado read') and U.Contains('  Estado = (') and (Veces('M.Marcha', P) = 2) and
    P.Contains('  E: Estado;'), Dice([JLeido['blockers'].Txt, U, P, Copy(R, 1, 500)]));
  // E5: la declaracion de lo que su unidad no usa
  var Udat := '''
    unit UDat;
    interface
    type
      IServ = interface
        procedure Arranca;
        function Lee: Integer;
        property Tam: Integer read Lee;
      end;
      TUno = class
      private
        FEdad: Integer;
      public
        property Edad: Integer read FEdad write FEdad;
      end;
      TDos = class
      private
        FEdad: Integer;
      public
        property Edad: Integer read FEdad write FEdad;
      end;
    implementation
    end.

    ''';
  var Uque := Format(UNI, ['UQue', 'uses'#10'  UDat;'#10'procedure Usa(const S: IServ);', '''
    procedure Usa(const S: IServ);
    var
      A: TUno;
      B: TDos;
    begin
      if S <> nil then
        S.Arranca;
      A := TUno.Create;
      B := TDos.Create;
      A.Edad := 3;
      B.Edad := 5;
      Writeln(A.Edad, B.Edad);
      if S <> nil then
        Writeln(S.Tam);
    end;
    ''']);
  B := Proyecto('sin_uso_en_su_unidad', ['App/P.dpr',
    Format(PROG, ['P', 'UDat in ''UDat.pas'','#10'  UQue in ''UQue.pas''', '', '  Usa(nil);']), 'App/UDat.pas', Udat,
    'App/UQue.pas', Uque]);
  F := B + '\App\UDat.pas';
  var Filas9: TArray<TArray<string>> := [
    ['una propiedad', '    property Edad', 'Edad'],
    ['la propiedad de una interfaz', '    property Tam', 'Tam'],
    ['un metodo de interfaz', '    procedure Arranca', 'Arranca']];
  for var Fila in Filas9 do
  begin
    Que := Fila[0];
    Aguja := Fila[1];
    Ident := Fila[2];
    Donde := Sitio(Udat, Aguja, Ident);
    D := TJson.De(Motor('delphi_definition', ['path', F, 'line', Donde.X, 'character', Donde.Y]));
    Check(Format('E5 definition desde la declaracion de %s que su unidad no usa: su linea', [Que]),
      (D['line'].Num = Donde.X + 1) and (D['name'].Txt = Ident), D.Txt);
  end;
  Renombra(B, 'App/UDat.pas', '    property Edad', 'Edad', 'Anios');
  P := LeeUno(B, 'App/UDat.pas');
  U := LeeUno(B, 'App/UQue.pas');
  Check('E5 ...y la propiedad se renombra desde ahi: ella y sus dos usos, la de la otra clase se queda, y compila',
    JLeido['applied'].Si and (Veces('property Anios:', P) = 1) and (Veces('property Edad:', P) = 1) and
    (Veces('A.Anios', U) = 2) and (Veces('B.Edad', U) = 2) and (Sale(B) = '35'),
    Dice([JLeido['blockers'].Txt, Copy(R, 1, 500)]));
  // E4: lo que tarda desde la declaracion, en una unidad grande donde el nombre sale como trozo de otros
  var Ugra := '''
    unit UGrande;
    interface
    type
      TCaja = class
      private
        FValor: Integer;
      public
        property Valor: Integer read FValor write FValor;
      end;
    procedure Usa(C: TCaja);
    implementation
    procedure Usa(C: TCaja);
    begin
      C.Valor := 3;
    end;

    ''' + string.Join('', CadaNumero(0, 1199, function(K: Integer): string
begin
  Result := Format('procedure Relleno%d;'#10'var'#10'  ValorA, ValorB: Integer;'#10'begin'#10'  ValorA := %d;'#10'  ' +
      'ValorB := ValorA + 1;'#10'  if ValorB > ValorA then'#10'    ValorA := ValorB;'#10'  Writeln(ValorA);'#10'end;'#10,
    [K, K]);
end)) + 'end.'#10;
  B := Proyecto('grande', ['App/P.dpr', Format(PROG, ['P', 'UGrande in ''UGrande.pas''', '', '  Usa(nil);']),
    'App/UGrande.pas', Ugra]);
  F := B + '\App\UGrande.pas';
  Donde := Sitio(Ugra, '    property Valor', 'Valor');
  // (la primera abre el proyecto)
  Motor('delphi_definition', ['path', F, 'line', Donde.X, 'character', Donde.Y]);
  var T0 := Segundos;
  D := TJson.De(Motor('delphi_definition', ['path', F, 'line', Donde.X, 'character', Donde.Y]));
  var Tardo := Segundos - T0;
  Check('E4 definition desde una declaracion en una unidad de 12.000 lineas: su linea, y en menos de 4 s',
    (D['line'].Num = Donde.X + 1) and (Tardo < 4), Dice([Format('%.1f s', [Tardo]), D.Txt]));
end;

initialization
  Apunta('rename_revisores_138', '1.38: lo que los revisores del 25-dic encontraron en el rename con el compilador de juez',
    TRenameRevisores138);

end.
