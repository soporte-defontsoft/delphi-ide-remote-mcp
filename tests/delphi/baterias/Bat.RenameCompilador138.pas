unit Bat.RenameCompilador138;

{ 1.38: el rename, con el COMPILADOR de juez y el project group de alcance (David, 24-dic-2026: "si el proyecto es
  unico, lo compilo. Si el proyecto pertenece a un project group, compilo el project group. Y si hay algun problema con
  el rename que he hecho, pues se quejara. Y lo que pasa en otra carpeta y en otro proyecto, a nosotros nos importa un
  bledo. Es que el IDE hace lo mismo").

  Antes de escribir se compila el proyecto en su sitio (dcc --lsif: de cada uso, a que declaracion va) y despues de
  escribir, otra vez: lo que el compilador dice de nuevo se DICE (compilerFindings, RENAME-043) y nada se deshace.

    C1 uno bueno: aplicado, el compilador lo comprobo (RENAME-044) y el programa escribe lo mismo
    C2 uno que deja de compilar: aplicado, y la respuesta lleva el error del compilador con su fichero y su linea
    C3 uno que compila y hace otra cosa: aplicado, y dice el uso que ahora va a otra declaracion
    C4 un proyecto que ya no compilaba: se renombra como antes y lo dice (RENAME-045); nada del compilador
    C5 nada queda en el proyecto (ni .dcu, ni .exe, ni indice) ni en la casa del servidor
    C6 un include de fuera de las raices: el compilador no se lanza (la puerta del build) y su contenido no sale
    G1 dos proyectos de UN project group que comparten una unidad: se renombra en los dos y se compilan los dos
    G2 los mismos SIN grupo: solo el del fichero; el otro ni se toca ni se mira
    G3 allroots ya no es un parametro del rename
    C7 un campo que se llama como el parametro de un metodo de SU clase: cambia el campo y el parametro se queda en sus
       tres sitios. ROJO en la r13: RENAME-017 por la declaracion del parametro en la cabecera de la implementacion,
       que el motor resuelve a si misma y de la que dcc no apunta nada (el completo de Sonnet, 25-dic-2026)
    S1 una unidad que ningun proyecto compila: se renombra, lo dice (RENAME-040) y la respuesta no habla de "this
       project". ROJO en la r13: traia RENAME-037 (el parcial de Sonnet)
    D1 un metodo que un form ata: se niega (RENAME-019) y el aviso lleva la linea y lo que ata. ROJO en la r13: solo el
       fichero
    M1 un metodo con un tocayo en OTRA clase (una de su unidad a la que nadie llama, y una de otra unidad): se renombra
       y los otros se quedan. ROJO en la r14: RENAME-017 por la cabecera de la implementacion del otro, de la que dcc
       no apunta nada y que el motor resuelve a su declaracion en la clase, no a si misma (el parcial de Fable,
       25-dic-2026: "renaming a method works only while its name is unique among the methods of the project")
    M2 lo mismo con los metodos de dos helpers, usados los dos en UNA linea; M3, con el de una clase anidada y el de la
       de fuera

  De tests\python\test_rename_compilador_138.py. }

interface

implementation

uses
  System.JSON, Bat.PruebaRename, Bat.BancoRename.Proyectos, System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}


type
  TRenameCompilador138 = class(TPruebaRename)
  strict private
    function Dicen: string;
    function Dos(const ANombre: string; AConGrupo: Boolean): string;
  public
    procedure Mide; override;
  end;

{ Lo que dice el compilador de cada sitio: 'UHilo.pas:7 E2137 ...'. }
function TRenameCompilador138.Dicen: string;
begin
  Result := string.Join(' | ', Cada(JLeido['compilerFindings'].Lista, function(const H: TJson): string
    begin
      Result := ExtractFileName(UnoUOtro(H['path'].Txt, H['file'].Txt)) + ':' + H['line'].Txt + ' ' + H['says'].Txt;
    end));
end;

{ Dos proyectos que comparten una unidad, con project group o sin el. }
function TRenameCompilador138.Dos(const ANombre: string; AConGrupo: Boolean): string;
begin
  var B := Proyecto(ANombre, ['Comun/UC.pas', Format(UNI, ['UC', 'function Comun(N: Integer): Integer;', '''
    function Comun(N: Integer): Integer;
    begin
      Result := N + 1;
    end;
    ''']), 'Uno/P1.dpr', Format(PROG, ['P1', 'UC in ''..\Comun\UC.pas'','#10'  U1 in ''U1.pas''', '  Writeln(De1);']), 'Uno/U1.pas', Format(UNI, ['U1', 'function De1: Integer;', '''
    uses UC;
    function De1: Integer;
    begin
      Result := Comun(1);
    end;
    ''']), 'Dos/P2.dpr', Format(PROG, ['P2', 'UC in ''..\Comun\UC.pas'','#10'  U2 in ''U2.pas''', '  Writeln(De2);']), 'Dos/U2.pas', Format(UNI, ['U2', 'function De2: Integer;', '''
    uses UC;
    function De2: Integer;
    begin
      Result := Comun(20);
    end;
    '''])], ['Uno/P1.dpr', 'Dos/P2.dpr']);
  if AConGrupo then
    EscribeElGrupo(B, 'Los2.groupproj', ['Uno/P1.dpr', 'Dos/P2.dpr']);
  Result := B;
end;

{ Las rutas de una foto, sin lo que llevan. }
function Rutas(const AFoto: TArray<string>): TArray<string>;
begin
  Result := Cada(AFoto, function(F: string): string
    begin
      Result := F.Substring(0, F.LastIndexOf('|'));
    end);
end;

procedure TRenameCompilador138.Mide;
begin
  var Fuera := Base + '\fuera';
  var Casa := Base + '\casa';
  for var C in [Fuera, Casa] do
    CreaCarpeta(C);
  Arranca(['LOCALAPPDATA=' + Casa], 240, '', '', 'rename-compilador');
  var UA := Format(UNI, ['UA', 'function Suma(A, B: Integer): Integer;', '''
    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;
    ''']);
    PonElDcc('C0 preparacion: el dcc64 de la instalacion activa');
  // C1: uno bueno
  var B := Proyecto('bueno', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UB in ''UB.pas''', '  Writeln(Doble(4));']), 'App/UA.pas', UA, 'App/UB.pas', Format(UNI, ['UB', 'function Doble(N: Integer): Integer;', '''
    uses UA;
    function Doble(N: Integer): Integer;
    begin
      Result := Suma(N, N);
    end;
    '''])]);
  var Antes := Sale(B);
  var F0 := Foto(B);
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  var F1 := Foto(B);
  var Despues := Sale(B);
  Check('C1 uno bueno: aplicado, comprobado por el compilador (RENAME-044) y el programa escribe lo mismo',
    JLeido['applied'].Si and JLeido['compilerChecked'].Si and Es(JLeido['compilerNote'].Txt, SN_RENAME_COMPILADO_FMT) and
    not (JLeido['compilerFindings'].Algo) and (Antes = Despues) and (Despues = '8'), Dice([Antes, Despues, Copy(R, 1, 400)]));
  // C5: nada queda (con el de arriba)
  Check('C5 en el proyecto solo cambian los ficheros renombrados: ni .dcu, ni .exe, ni indice',
    Iguales(Rutas(F0), Rutas(F1)) and
    Iguales(Ordena(SoloNombres(Rutas(Menos(F1, F0)))), ['UA.pas', 'UB.pas']), Junta(Menos(F1, F0)));
  // (la carpeta del juez cuelga de la del exe del servidor, <srv>\__delphi-temp\compila: se miraba bajo LOCALAPPDATA, donde
  // nunca escribe, y la comprobacion no podia salir roja - revisores rev5 y rev8 de la 1.38)
  var Suya := Base + '\srv\__delphi-temp\compila';
  var Sobras := Ficheros(Suya, '*');
  Check('C5 ...ni en la casa del servidor: su carpeta de compilar existe y queda vacia', TDirectory.Exists(Suya) and
    (Sobras = nil), Dice([TDirectory.Exists(Suya), Junta(Copy(Sobras, 0, 4))]));
  // C2: deja de compilar (el override de un virtual de la RTL: su nombre lo pone la RTL)
  B := Proyecto('roto', ['App/P.dpr', Format(PROG, ['P', 'System.SysUtils,'#10'  UHilo in ''UHilo.pas''', '  with TMiHilo.Create(False) do Writeln(WaitFor);']), 'App/UHilo.pas', Format(UNI, ['UHilo', '''
    uses System.Classes;
    type
      TMiHilo = class(TThread)
      protected
        procedure Execute; override;
      end;
    ''', '''
    procedure TMiHilo.Execute;
    begin
      ReturnValue := 7;
    end;
    '''])]);
  Renombra(B, 'App/UHilo.pas', 'procedure Execute', 'Execute', 'Ejecuta');
  Check('C2 uno que deja de compilar: aplicado, y dice el error del compilador con su fichero y su linea (RENAME-043)',
    JLeido['applied'].Si and Es(JLeido['note'].Txt, SN_RENAME_EL_COMPILADOR_FMT) and Dicen.Contains('UHilo.pas') and
    Dicen.Contains('E2137') and Todos(JLeido['compilerFindings'].Lista, function(const H: TJson): Boolean
begin
  Result := (H['line'].Num(0) > 0);
end), Dice([Dicen, Copy(R, 1, 300)]));
  Check('C2 ...con solo errores, la nota ofrece cambiar esos sitios o renombrar de vuelta',
    TRegEx.Match(JLeido['note'].Txt, PatronDeFormato(SF_RENAME_SALIDA_DE_ERRORES)).Success and
    not TRegEx.Match(JLeido['note'].Txt, PatronDeFormato(SF_RENAME_SALIDA_DE_USOS)).Success, Copy(JLeido['note'].Txt, 1, 700));
  Check('C2 ...y el proyecto, de verdad, ya no compila: lo que dice es cierto',
    (Sale(B)).Contains('NO COMPILA'));
  // C3: compila y hace otra cosa (el uses decide a quien se llama)
  B := Proyecto('captura', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UB in ''UB.pas'','#10'  UC in ''UC.pas''', '  Writeln(Dame);']), 'App/UA.pas', UA, 'App/UB.pas', Format(UNI, ['UB', 'function Total(A, B: Integer): Integer;', '''
    function Total(A, B: Integer): Integer;
    begin
      Result := A * B * 100;
    end;
    ''']), 'App/UC.pas', Format(UNI, ['UC', 'function Dame: Integer;', '''
    uses UA, UB;
    function Dame: Integer;
    begin
      Result := Suma(2, 3);
    end;
    '''])]);
  Antes := Sale(B);
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  Despues := Sale(B);
  Check('C3 uno que compila y hace otra cosa (5 pasa a 600): aplicado, y dice el uso que ahora va a otra declaracion',
    JLeido['applied'].Si and Iguales([Antes, Despues], ['5', '600']) and Dicen.Contains('went to') and
    Dicen.Contains('UC.pas') and Es(JLeido['note'].Txt, SN_RENAME_EL_COMPILADOR_FMT),
    Dice([Antes, Despues, Dicen, Copy(R, 1, 300)]));
  // (ROJO en la r14: la nota ofrecia "or rename it back", y la vuelta contestaba verde con el programa en 600)
  Check('C3 ...con un uso que cambio de declaracion, la nota NO ofrece renombrar de vuelta: dice que esos sitios se ' +
      'cambian a mano', TRegEx.Match(JLeido['note'].Txt, PatronDeFormato(SF_RENAME_SALIDA_DE_USOS)).Success and
    not TRegEx.Match(JLeido['note'].Txt, PatronDeFormato(SF_RENAME_SALIDA_DE_ERRORES)).Success,
    Copy(JLeido['note'].Txt, 1, 700));
  Renombra(B, 'App/UA.pas', 'function Total', 'Total', 'Suma');
  var Jv := JLeido;
  var Rv := R;
  Check('C3 ...y es verdad: la vuelta se aplica, deja el uso de UC.pas como esta, y el programa sigue escribiendo 600',
    Jv['applied'].Si and TextoUtf8(B + '\App\UC.pas').Contains('Result := Total(2, 3);') and
    (Sale(B) = '600'), Copy(Rv, 1, 500));
  // C4: ya no compilaba
  B := Proyecto('nocompila', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas'','#10'  UX in ''UX.pas''', '  Writeln(Suma(1, 2));']), 'App/UA.pas', UA, 'App/UX.pas', Format(UNI, ['UX', 'procedure Nada;', '''
    procedure Nada;
    begin
      EstoNoExiste(1);
    end;
    '''])]);
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  var Avisos := string.Join(' ', JLeido['warnings'].Textos);
  // (con su nombre de verdad: dcc lo dice en minusculas, y la r14 lo repetia asi)
  Check('C4 un proyecto que ya no compilaba: se renombra como antes y lo dice (RENAME-045, con el error que ya tenia)',
    JLeido['applied'].Si and JLeido['compilerChecked'].No and Es(Avisos, SN_RENAME_SIN_COMPILAR_FMT) and
    Avisos.Contains('UX.pas(') and not (JLeido['compilerFindings'].Algo), Copy(R, 1, 500));
  // C6: un include de fuera de las raices
  Esc(Fuera + '\secreto.inc', 'const'#10'  CLAVE = ''SECRETO-48151623'';'#10);
  B := Proyecto('fuera', ['App/P.dpr', Format(PROG,
    ['P', 'UA in ''UA.pas'','#10'  UI in ''UI.pas''', '  Writeln(Suma(1, 2));']), 'App/UA.pas', UA, 'App/UI.pas',
    Format(UNI, ['UI', '', '{$I ''' + Fuera + '\secreto.inc''}'])]);
  Renombra(B, 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  Check('C6 un include de fuera de las raices: el compilador no se lanza (la puerta del build) y lo dice',
    JLeido['compilerChecked'].No and Es(string.Join(' ', JLeido['warnings'].Textos), SN_RENAME_SIN_COMPILAR_FMT),
    Copy(R, 1, 500));
  Check('C6 ...y nada de lo de fuera sale en la respuesta', Es(R, SN_RENAME_SIN_COMPILAR_FMT) and
    not R.Contains('SECRETO') and not R.Contains('CLAVE'), Copy(R, 1, 300));
  // G: dos proyectos que comparten una unidad
  B := Dos('con_grupo', True);
  Renombra(B, 'Uno/U1.pas', 'Comun(1)', 'Comun', 'Compartida');
  var U2 := TextoUtf8(B + '\Dos\U2.pas');
  var C1 := Sale(B, 'Uno/P1.dpr');
  var C2 := Sale(B, 'Dos/P2.dpr');
  Check('G1 dos proyectos de UN project group: se renombra en los dos, y los dos siguen compilando', JLeido['applied'].Si and
    U2.Contains('Compartida(20)') and Iguales([C1, C2], ['2', '21']), Dice([C1, C2, Copy(R, 1, 400)]));
  Check('G1 ...y el compilador compilo los dos (RENAME-044 nombra los dos proyectos)', JLeido['compilerChecked'].Si and
    JLeido['compilerNote'].Trae('P1.dproj') and JLeido['compilerNote'].Trae('P2.dproj'),
    Copy(JLeido['compilerNote'].Txt, 1, 300));
  B := Dos('sin_grupo', False);
  var Antes2 := Crudo(B + '\Dos\U2.pas');
  Renombra(B, 'Uno/U1.pas', 'Comun(1)', 'Comun', 'Compartida');
  Check('G2 los mismos SIN grupo: se renombra en el del fichero, y el otro proyecto ni se toca', JLeido['applied'].Si and
    (Crudo(B + '\Dos\U2.pas') = Antes2) and (Sale(B, 'Uno/P1.dpr') = '2'), Copy(R, 1, 400));
  Check('G2 ...y la respuesta dice su alcance: el proyecto y su grupo, nada mas (RENAME-037)',
    Es(JLeido['otherProjectsNote'].Txt, SN_RENAME_SOLO_APLICADO) and not JLeido['compilerNote'].Trae('P2'),
    Dice([JLeido['otherProjectsNote'].Txt, JLeido['compilerNote'].Txt]));
  // G3: con project group, lo que NINGUNO del grupo compila no es de este rename (rev6 de la 1.38: ROJO contra la version del
  // commit 4b7a3a75, que lo negaba con RENAME-018, RENAME-017 y RENAME-019; sin grupo, y antes de la 1.38, no) (lo que sigue a
  // este caso es otra vez del de arriba)
  var BDeG2 := B;
  // nadie las compila: ni listadas ni en un search path el otro del grupo no usa UA, y su form tiene un componente que se
  // llama igual
  B := Proyecto('grupo_y_lo_de_nadie', ['Uno/P1.dpr', Format(PROG, ['P1', 'UA in ''UA.pas''', '  Writeln(Total(1, 2));']), 'Uno/UA.pas', Format(UNI, ['UA', 'function Total(A, B: Integer): Integer;', '''
    function Total(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;
    ''']), 'Uno/viejo/UCopia.pas', Format(UNI, ['UCopia', 'function Total(A, B: Integer): Integer;', '''
    function Total(A, B: Integer): Integer;
    begin
      Result := A - B;
    end;
    procedure X;
    begin
      Total(1, 2);
    end;
    ''']), 'Uno/viejo/USuelto.pas', Format(UNI, ['USuelto', 'procedure Y;', '''
    uses UNoEsta;
    procedure Y;
    begin
      Total(3, 4);
    end;
    ''']), 'Dos/P2.dpr', '''
    program P2;
    uses
      Vcl.Forms,
      UForm in 'UForm.pas' {Form2};
    begin
      Application.Initialize;
      Application.CreateForm(TForm2, Form2);
      Application.Run;
    end.

    ''', 'Dos/UForm.pas', '''
    unit UForm;
    interface
    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;
    type
      TForm2 = class(TForm)
        Total: TLabel;
      end;
    var
      Form2: TForm2;
    implementation
    {$R *.dfm}
    end.

    ''', 'Dos/UForm.dfm', '''
    object Form2: TForm2
      Left = 0
      Top = 0
      Caption = 'Dos'
      ClientHeight = 100
      ClientWidth = 200
      object Total: TLabel
        Left = 8
        Top = 8
        Width = 30
        Height = 15
        Caption = 'x'
      end
    end

    '''], ['Uno/P1.dpr']);
  EscribeElDproj(B, 'Dos/P2.dpr', nil, '', '', 'VCL');
  EscribeElGrupo(B, 'Los2.groupproj', ['Uno/P1.dpr', 'Dos/P2.dpr']);
  var DeNadie: TArray<string> := [B + '\Uno\viejo\UCopia.pas', B + '\Uno\viejo\USuelto.pas', B + '\Dos\UForm.dfm'];
  var ComoEstaban := Cada(DeNadie, function(F: string): string
begin
  Result := Crudo(F);
end);
  Renombra(B, 'Uno/UA.pas', 'function Total', 'Total', 'Monto');
  Check('G3 con grupo: ni dos fuentes que nadie compila ni el form de otro proyecto del grupo (un componente que se ' +
      'llama igual) niegan el rename, ni cambian', JLeido['applied'].Si and not (JLeido['blockers'].Algo) and
    Iguales(Cada(DeNadie, function(F: string): string
begin
  Result := Crudo(F);
end), ComoEstaban) and (Sale(B, 'Uno/P1.dpr') = '3'), Copy(R, 1, 700));
  Check('G3 ...y los dos fuentes van dichos en otherFiles',
    Iguales(Ordena(Cada(JLeido['otherFiles'].Textos, function(X: string): string
begin
  Result := ExtractFileName(X);
end)), ['UCopia.pas', 'USuelto.pas']), JLeido['otherFiles'].Txt);
  B := BDeG2;
  // G3: allroots ya no existe en el rename
  Renombra(B, 'Uno/U1.pas', 'Compartida(1)', 'Compartida', 'OtraVez', 'preview', Obj(['allroots', True]));
  Check('G3 allroots ya no es un parametro del rename: lo dice, y no renombra nada', R.Contains('allroots') and
    not (JLeido['applicable'].Algo), Copy(R, 1, 300));
  // C7: un campo que se llama como el parametro de un metodo de su clase
  var Ucaja := Format(UNI, ['UCaja', '''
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
      Self.Total := Self.Total + Total;
    end;
    function TCaja.Leer: Integer;
    begin
      Result := Total;
    end;
    ''']);
  B := Proyecto('campo', ['App/P.dpr', Format(PROG,
    ['P', 'UCaja in ''UCaja.pas''', '  with TCaja.Create do begin Sumar(3); Sumar(4); Writeln(Leer); end;']), 'App/UCaja.pas',
    Ucaja]);
  Antes := Sale(B);
  Renombra(B, 'App/UCaja.pas', '    Total: Integer;', 'Total', 'Acumulado');
  Despues := Sale(B);
  var T := TextoUtf8(B + '\App\UCaja.pas');
  Check('C7 un campo que se llama como el parametro de un metodo de su clase: aplicado, comprobado por el compilador, y ' +
      'el programa escribe lo mismo', JLeido['applied'].Si and JLeido['compilerChecked'].Si and (Antes = Despues) and
    (Despues = '7'), Dice([Antes, Despues, Copy(R, 1, 600)]));
  Check('C7 ...el parametro se queda en sus tres sitios (y se listan en lookalikes) y el campo cambia en los suyos',
    T.Contains('procedure Sumar(Total: Integer);') and T.Contains('procedure TCaja.Sumar(Total: Integer);') and
    T.Contains('Self.Acumulado := Self.Acumulado + Total;') and T.Contains('Acumulado: Integer;') and
    T.Contains('Result := Acumulado;') and (Veces('resolvedTo', R) = 3), Dice([Copy(T, 1, 500), Veces('resolvedTo', R)]));
  // M: un metodo con un tocayo en otra clase (lo normal en un proyecto: Load, Save, Clear...)
  var Udos := Format(UNI, ['UDos', '''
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
    ''']);
  var Uotra := Format(UNI, ['UOtra', '''
    type
      TC = class
      public
        function Dame: Integer;
      end;
      TFuera = class
      public
        type
          TDentro = class
          public
            function Valor: Integer;
          end;
        function Valor: Integer;
      end;
      TTextoHelper = record helper for string
        function Doble: string;
      end;
      TEnteroHelper = record helper for Integer
        function Doble: Integer;
      end;
    ''', '''
    function TC.Dame: Integer;
    begin
      Result := 30;
    end;
    function TFuera.TDentro.Valor: Integer;
    begin
      Result := 500;
    end;
    function TFuera.Valor: Integer;
    begin
      Result := 4000;
    end;
    function TTextoHelper.Doble: string;
    begin
      Result := Self + Self;
    end;
    function TEnteroHelper.Doble: Integer;
    begin
      Result := Self * 2;
    end;
    ''']);
  B := Proyecto('tocayos', ['App/P.dpr', Format(PROG,
    ['P', 'UDos in ''UDos.pas'','#10'  UOtra in ''UOtra.pas''',
    '  var S: string := ''ab'';'#10'  var N: Integer := 4;'#10'  Writeln(TA.Create.Dame + TC.Create.Dame + ' +
        'TFuera.TDentro.Create.Valor + TFuera.Create.Valor, S.Doble, N.Doble);']), 'App/UDos.pas', Udos, 'App/UOtra.pas',
    Uotra]);
  Antes := Sale(B);
  Renombra(B, 'App/UDos.pas', 'function TA.Dame', 'Dame', 'Toma');
  var J1 := JLeido;
  var R1 := R;
  Renombra(B, 'App/UOtra.pas', 'function TTextoHelper.Doble', 'Doble', 'Duplica');
  var J2 := JLeido;
  var R2 := R;
  Renombra(B, 'App/UOtra.pas', 'function TFuera.TDentro.Valor', 'Valor', 'Cifra');
  var J3 := JLeido;
  var R3 := R;
  Despues := Sale(B);
  var T1 := TextoUtf8(B + '\App\UDos.pas');
  var T2 := TextoUtf8(B + '\App\UOtra.pas');
  var P := TextoUtf8(B + '\App\P.dpr');
  Check('M1 un metodo con un tocayo en otra clase (una de su unidad que nadie llama, otra de otra unidad): aplicado, ' +
      'comprobado por el compilador, y los otros se quedan', J1['applied'].Si and J1['compilerChecked'].Si and
    T1.Contains('function TA.Toma: Integer;') and T1.Contains('function TB.Dame: Integer;') and
    (Veces('function Dame: Integer;', T1) = 1) and T2.Contains('function TC.Dame: Integer;') and
    P.Contains('TA.Create.Toma + TC.Create.Dame'), Dice([Copy(R1, 1, 700), Copy(T1, 1, 300)]));
  Check('M2 el metodo de un helper con un tocayo en otro helper, usados los dos en UNA linea: cambia solo el suyo',
    J2['applied'].Si and J2['compilerChecked'].Si and T2.Contains('function TTextoHelper.Duplica: string;') and
    T2.Contains('function TEnteroHelper.Doble: Integer;') and P.Contains('S.Duplica, N.Doble'),
    Dice([Copy(R2, 1, 700), Cola(P, 160)]));
  Check('M3 el metodo de una clase anidada con un tocayo en la de fuera: cambia solo el suyo', J3['applied'].Si and
    J3['compilerChecked'].Si and T2.Contains('function TFuera.TDentro.Cifra: Integer;') and
    T2.Contains('function TFuera.Valor: Integer;') and P.Contains('TFuera.TDentro.Create.Cifra + TFuera.Create.Valor'),
    Dice([Copy(R3, 1, 700), Cola(P, 160)]));
  Check('M ...y el programa escribe lo mismo que antes de los tres renombrados', (Antes = Despues) and (Despues = '4531abab8'),
    Dice([Antes, Despues]));
  // S1: una unidad que ningun proyecto compila
  B := Jaula + '\suelta';
  Esc(B + '\ULibre.pas', Format(UNI, ['ULibre', 'function Tres(N: Integer): Integer;',
    'function Tres(N: Integer): Integer;'#10'begin'#10'  Result := N * 3;'#10'end;']));
  Renombra(B, 'ULibre.pas', 'function Tres', 'Tres', 'PorTres');
  Check('S1 una unidad suelta: aplicado, lo dice (RENAME-040), y ni RENAME-035 ni RENAME-037: no hay proyecto del que hablar',
    JLeido['applied'].Si and Alguno(JLeido['warnings'].Textos, function(const W: string): Boolean
begin
  Result := Es(W, SN_RENAME_SIN_PROYECTO_FMT);
end) and not JLeido['otherProjectsNote'].Hay and not Es(R, SN_RENAME_SOLO_APLICADO) and
  not Es(R, SN_RENAME_SOLO_SU_PROYECTO), Copy(R, 1, 600));
  // S2: la suelta con un .dproj CERCA que no la compila, y que ademas no compila: ni se compila ese proyecto ni se habla de su
  // error (rev8 de la 1.38: ROJO contra el commit 4b7a3a75 - compilaba entero el proyecto de al lado en cada preview y en cada
  // apply, y RENAME-045 traia el error de un proyecto que no es el suyo)
  B := Proyecto('suelta_con_vecino', ['App/P.dpr', Format(PROG, ['P', 'UA in ''UA.pas''', '  Writeln(Suma(1, 2));']), 'App/UA.pas', Format(UNI, ['UA', 'function Suma(A, B: Integer): Integer;', '''
    function Suma(A, B: Integer): Integer;
    begin
      EstoNoExiste(1);
      Result := A + B;
    end;
    ''']), 'App/sub/ULibre.pas', Format(UNI, ['ULibre', 'function Tres(N: Integer): Integer;', '''
    function Tres(N: Integer): Integer;
    begin
      Result := N * 3;
    end;
    '''])]);
  Renombra(B, 'App/sub/ULibre.pas', 'function Tres', 'Tres', 'PorTres');
  Check('S2 una suelta con un proyecto cerca que no la compila (y que no compila): aplicado con RENAME-040, sin juez y ' +
      'sin el error del vecino', JLeido['applied'].Si and Alguno(JLeido['warnings'].Textos, function(const W: string): Boolean
begin
  Result := Es(W, SN_RENAME_SIN_PROYECTO_FMT);
end) and not Es(R, SN_RENAME_SIN_COMPILAR_FMT) and not R.Contains('EstoNoExiste') and not JLeido['compilerChecked'].Hay,
  Copy(R, 1, 700));
  // S3: la unidad junto a su .dpr, usada sin "in", en un proyecto sin search path (el de delphi_create): ES de su proyecto,
  // que dcc la busca ahi (rev6 de la 1.38: ROJO contra la r14 - LSP-062 en diagnostics, LSP-064 en references con un uso suyo
  // confirmado en el .dpr, y el rename con RENAME-040 y RENAME-044 a la vez)
  var D := Jaula + '\junto_al_dpr\P';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 120);
  Esc(D + '\UA.pas', UA);
  Esc(D + '\P.dpr', 'program P;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  UA;'#10'begin'#10'  Writeln(Suma(1, 2));'#10'end.'#10);
  var SinRuta := not TextoUtf8(D + '\P.dproj').Contains('<DCC_UnitSearchPath>');
  var Rd := Llama('delphi_diagnostics', ['path', D + '\UA.pas'], 150);
  var Rr := Llama('delphi_references', Con(DondeEsta(Jaula + '\junto_al_dpr', 'P/UA.pas', 'function Suma', 'Suma'), []), 200);
  Renombra(Jaula + '\junto_al_dpr', 'P/UA.pas', 'function Suma', 'Suma', 'Mas');
  Check('S3 (el caso es el que es) el .dproj de delphi_create no trae search path', SinRuta, 'trae uno');
  Check('S3 la unidad junto a su .dpr, sin "in": es de su proyecto - ni LSP-062, ni LSP-064, ni RENAME-040 - y el ' +
      'compilador la juzga', not Es(Rd, SN_DIAG_PROYECTO_CERCANO) and not Es(Rr, SN_REFS_SIN_PROYECTO) and
    JLeido['applied'].Si and JLeido['compilerChecked'].Si and not Es(R, SN_RENAME_SIN_PROYECTO_FMT),
    Dice([Copy(Rd, 1, 200), Cola(Rr, 300), Copy(R, 1, 500)]));
  // D1: un metodo que un form ata por su nombre
  B := Proyecto('form', ['App/P.dpr', Format(PROG, ['P', 'UF in ''UF.pas''', '  Writeln(1);']), 'App/UF.pas', Format(UNI, ['UF', '''
    uses System.Classes;
    type
      TF = class(TComponent)
      published
        procedure Pulsa(Sender: TObject);
      end;
    ''', 'procedure TF.Pulsa(Sender: TObject);'#10'begin'#10'end;']), 'App/UF.dfm', '''
    object F: TF
      object B: TButton
        OnClick = Pulsa
      end
    end

    ''']);
  Renombra(B, 'App/UF.pas', 'procedure Pulsa', 'Pulsa', 'Aprieta', 'preview');
  Check('D1 un metodo que un form ata: no aplicable (RENAME-019), y RENAME-005 dice su linea y lo que ata',
    not (JLeido['applicable'].Algo) and Alguno(JLeido['blockers'].Textos, function(const X: string): Boolean
begin
  Result := Es(X, SR_RENAME_DESIGNER_FMT);
end) and Alguno(JLeido['warnings'].Textos, function(const W: string): Boolean
begin
  Result := Es(W, SN_RENAME_DESIGNER_HIT_FMT) and W.Contains('line 3 (OnClick = Pulsa)');
end), Copy(R, 1, 700));
end;

initialization
  Apunta('rename_compilador_138', '1.38: el rename con el compilador y el project group', TRenameCompilador138);

end.
