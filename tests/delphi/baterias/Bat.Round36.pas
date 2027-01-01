unit Bat.Round36;

{ E2E battery: delphi_symbols deja de dar firmas FALSAS.

  El "name" que devuelve DelphiLSP en documentSymbol NO es un nombre: es una
  firma RENDERIZADA, y pierde cosas. Medido con esta misma sonda:

      fuente:    function Alta(const A: string; B: Integer = 0): Boolean;
      DelphiLSP: Alta(const A: string; B: Integer): Boolean
      fuente:    FBuffer: array [0 .. 7] of Byte;
      DelphiLSP: FBuffer: Byte

  Un parametro opcional pasaba por obligatorio y un array desaparecia. Lo peor
  que puede hacer una tool de lectura es contestar algo falso con seguridad: el
  agente respeta esa firma y escribe una llamada que no compila.

  El renderizador bueno YA EXISTIA en el mismo fichero -el digest de carpeta lee
  el fuente como texto y acierta-; el camino de UN fichero lo ignoraba.

    S1  la firma del summary lleva el valor por defecto
    S2  ...y el rango del array, y el "= (...)" de una constante tipada
    S3  el digest de carpeta sigue acertando (no se ha roto al compartirlo)
    S4  una rutina GLOBAL ya no se anuncia como "method" (kind 6 del LSP)
    S5  filter busca por NOMBRE: devuelve name limpio y decl real
    S6  filter NO casa por tipo ("string" daba 9 falsos por la firma)
    S7  un .dpr no sale como secciones VACIAS (su arbol es plano)
    S8  mode=full tambien lleva la declaracion real
    S9  una linea que es solo comentario no se pega dentro de la firma
    S10 el rechazo del ancla multilinea dice por donde SI se puede
    S11 el digest lee la estructura sin comentarios (1.10.0, el lexico de la
        casa): lo comentado no se declara, un // no se come la siguiente y un
        '(' de una cadena no deja la union abierta; y (revisor de la 1.10.0)
        la linea que cierra un comentario abierto en la firma va con ella, y
        el // de una firma partida no comenta lo que se le une
    S12 un contenedor dice '(+N inside)', como promete la descripcion

  De tests\python\test_round36.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  SONDA = '''
    unit Sonda;

    interface

    const
      TOPE = 7;
      NOMBRES: array [0 .. 2] of string = ('a', 'b', 'c');

    type
      TCosa = class
      private
        FBuffer: array [0 .. 7] of Byte;
      public
        function Alta(const A: string; B: Integer = 0): Boolean;
        property Larga: string
          { una nota justo en medio de la declaracion }
          read FNombre;
      end;

    function Global(const A, B: string; C: Integer = 5): string;

    implementation

    function Global(const A, B: string; C: Integer = 5): string;
    begin
      Result := A + B;
    end;

    function TCosa.Alta(const A: string; B: Integer = 0): Boolean;
    begin
      Result := A <> '';
    end;

    end.

    ''';
  DPR = '''
    program Sonda2;

    uses
      System.SysUtils;

    function Uno(A: Integer = 3): Integer;
    begin
      Result := A;
    end;

    begin
      WriteLn(Uno);
    end.

    ''';
  TOK = 'r36';

type
  TRound36 = class(TPrueba)
  strict private
    function Sinaviso(const S: string): string;
  public
    procedure Mide; override;
  end;

function TRound36.Sinaviso(const S: string): string;
begin
  // el aviso va DETRAS del JSON y ahora empieza por su etiqueta: se corta por ella, nombrada por su constante (antes por la
  // frase '[warning')
  Result := S.Split([Format(' [%s]', [Etiqueta(SN_LSP_NO_SETTINGS_WARNING)])])[0];
end;

procedure TRound36.Mide;
begin
  var Exedir := Base + '\srv';
  CreaCarpeta(Exedir);
  // La sonda: cada constructo que el LSP renderiza mal, uno por linea.
  // Un .dpr: DelphiLSP devuelve su arbol PLANO, sin secciones.
  CreaCarpeta(Jaula + '\u');
  var PAS := Jaula + '\u\Sonda.pas';
  EscribeDos(PAS, SONDA);
  var Dprp := Jaula + '\u\Sonda2.dpr';
  EscribeDos(Dprp, DPR);
  // S11: medido el 2-oct-2026 con la sonda del lexico, la 'Vieja' comentada salia como declaracion y 'Otra' desaparecia pegada
  // a la nota de 'Alta'
  CreaCarpeta(Jaula + '\d');
  EscribeDos(Jaula + '\d\UDig.pas', string.Join(#10, TArray<string>.Create('unit UDig;', '', 'interface', '', '{', 'procedure Vieja;', '}', '',
    'function Alta(const A: string; B: Integer = 0): Boolean; // la nota', 'procedure Otra;', '', 'const', '  Abre = ''('';',
    'procedure Tercera;', '', 'function Tres(A: Integer { the a', '  param }', '  ): Integer;',
    'function Baz(X: Integer; // la x', '  Y: Integer): Integer;', 'function Cuatro(A: Integer;', '  { una nota',
    '    larga }', '  B: Integer): Integer;', 'function Cinco(A: Integer;', '  { otra', '    nota } B: Integer): Integer;', '',
    'implementation', '', 'end.', '')));
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R36]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  // espera a que ESCUCHE (antes un sleep fijo de 3 s)
  ArrancaHttp(Port);
  // sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
  Cliente(Port, TOK, 180, 'r36');
  var Res := Sinaviso(Llama('delphi_symbols', ['path', PAS, 'mode', 'summary']));
  var LasDos := string.Join(' || ', Cada(Dentro(TJson.Cargado(Res)['sections'].Lista, 'symbols'), function(const X: TJson): string
begin
  Result := X.Txt;
end)) + ' || ' +
    string.Join(' || ', TJson.Cargado(Res)['symbols'].Textos);
  // S1
  Check('S1 la firma del summary conserva el valor por defecto', LasDos.Contains('B: Integer = 0'), Copy(LasDos, 1, 220));
  Check('S1b ...y tambien en la rutina global', LasDos.Contains('C: Integer = 5'), Copy(LasDos, 1, 220));
  // S2
  Check('S2 la constante tipada conserva el rango y el valor',
    LasDos.Contains('array [0 .. 2] of string = (''a'', ''b'', ''c'')'), Copy(LasDos, 1, 220));
  // S4
  Check('S4 una rutina global no se anuncia como "method"', LasDos.Contains('function Global') and
    not LasDos.Contains('method Global'), Copy(LasDos, 1, 220));
  // S9 en mode=full y con el control al lado: el summary NO ensena los miembros de TCosa ('+3 inside'), asi que la property
  // Larga ni salia y la negativa pasaba sin medir nada. En full sale su declaracion, entera hasta el read (revisor de baterias
  // de la 1.27)
  var Fu9 := Sinaviso(Llama('delphi_symbols', ['path', PAS, 'mode', 'full']));
  var Larga9: string;
  if Fu9.Contains('Larga') then
    Larga9 := Copy(Fu9.Substring(Fu9.IndexOf('Larga')), 1, 200)
  else
    Larga9 := Copy(Fu9, 1, 260);
  Check('S9 una linea que es solo comentario no se pega a la firma', not Fu9.Contains('una nota justo en medio') and
    TRegEx.Match(Fu9, 'Larga[^"]*read FNombre').Success, Larga9);
  // S12 un contenedor dice cuantos lleva dentro como lo promete la descripcion de la tool ('+N inside'): el arbol lo escribia
  // en castellano, '(+3 dentro)' (revisor de tokens del 4-oct-2026)
  Check('S12 el contenedor dice "(+N inside)", como su descripcion',
    TRegEx.Match(LasDos, 'TCosa[^|]*\(\+\d+ inside\)').Success and not LasDos.Contains('dentro)'), Copy(LasDos, 1, 260));
  // S3
  var Dig := TJson.Cargado(Sinaviso(Llama('delphi_symbols', ['path', Jaula + '\u'])));
  var Decls := Cada(Dentro(DeCadaGrupo(Dig, 'units'), 'declares'), function(const D: TJson): string
begin
  Result := D.Debe('decl').Txt;
end);
  Check('S3 el digest de carpeta sigue acertando tras compartir el lector', Alguno(Decls, function(const D: string): Boolean
begin
  Result := D.Contains('B: Integer = 0');
end) and Alguno(Decls, function(const D: string): Boolean
begin
  Result := D.Contains('array [0 .. 7] of Byte');
end), Copy(Junta(Decls), 1, 240));
  // El pegado de comentarios SOLO se veia aqui: el digest une lineas para leer una declaracion entera, y una nota en medio
  // entraba dentro de la firma. El summary no lo sufria porque no leia el fuente... que era justamente el otro bug.
  Check('S9b el digest tampoco pega el comentario dentro de la property', Alguno(Decls, function(const D: string): Boolean
begin
  Result := D.Contains('property Larga');
end) and not Alguno(Decls, function(const D: string): Boolean
begin
  Result := D.Contains('una nota justo en medio');
end), Copy(Junta(Decls), 1, 300));
  var Dg := TJson.Cargado(Sinaviso(Llama('delphi_symbols', ['path', Jaula + '\d'])));
  var Dd := Cada(Dentro(DeCadaGrupo(Dg, 'units'), 'declares'), function(const D: TJson): string
begin
  Result := D.Debe('decl').Txt;
end);
  Check('S11a una declaracion dentro de un comentario de llave no sale en el digest',
    not Alguno(Dd, function(const D: string): Boolean
begin
  Result := D.Contains('Vieja');
end), Copy(Junta(Dd), 1, 300));
  Check('S11b un // detras de una firma no le pega la declaracion de la linea siguiente', MatchStr('procedure Otra;', Dd) and
    Alguno(Dd, function(const D: string): Boolean
begin
  Result := D.StartsWith('function Alta') and not D.Contains('Otra');
end), Copy(Junta(Dd), 1, 300));
  Check('S11c un ''('' dentro de una cadena no deja la union abierta', MatchStr('procedure Tercera;', Dd),
    Copy(Junta(Dd), 1, 300));
  // revisor de codigo de la 1.10.0, medido con una sonda: la linea que cierra el comentario se saltaba ('function Tres(A:
  // Integer { the a ): Integer;'), y el // de la primera linea comentaba lo que se le unia
  Check('S11d la linea que cierra un comentario abierto en la firma va con ella',
    MatchStr('function Tres(A: Integer { the a param } ): Integer;', Dd), Cola(Junta(Dd), 400));
  Check('S11e el // de una firma partida no se queda en medio de la declaracion',
    MatchStr('function Baz(X: Integer; Y: Integer): Integer;', Dd), Cola(Junta(Dd), 400));
  Check('S11f ...y una nota de varias lineas en una linea suya se salta entera',
    MatchStr('function Cuatro(A: Integer; B: Integer): Integer;', Dd), Cola(Junta(Dd), 400));
  Check('S11g ...tambien cuando cierra delante de codigo: va el codigo, no el resto de la nota',
    MatchStr('function Cinco(A: Integer; B: Integer): Integer;', Dd), Cola(Junta(Dd), 400));
  // S5
  var Fi := TJson.Cargado(Sinaviso(Llama('delphi_symbols', ['path', PAS, 'filter', 'alta'])));
  var M0 := Fi.Debe('matches').Debe('[0]');
  Check('S5 filter devuelve el NOMBRE limpio, no la firma', MatchStr(M0.Debe('name').Txt, ['Alta', 'TCosa.Alta']),
    Copy(M0.Txt, 1, 200));
  Check('S5b ...y la declaracion REAL aparte', M0['decl'].Trae('B: Integer = 0'), Copy(M0.Txt, 1, 200));
  // S6
  var Fs := TJson.Cargado(Sinaviso(Llama('delphi_symbols', ['path', PAS, 'filter', 'string'])));
  Check('S6 filter no casa por TIPO (buscaba dentro de la firma)', Fs.Debe('total').Num = 0, Copy(Fs.Txt, 1, 200));
  Check('S6b ...y el cero se explica, no se deja a secas', Es(Fs['note'].Txt, SN_SYMBOLS_FILTER_NONE), Copy(Fs.Txt, 1, 200));
  // S8
  var Fu := Sinaviso(Llama('delphi_symbols', ['path', PAS, 'mode', 'full']));
  Check('S8 mode=full tambien lleva la declaracion real', Fu.Contains('"decl"') and Fu.Contains('B: Integer = 0'),
    Copy(Fu, 1, 200));
  // S7
  var Dp := TJson.Cargado(Sinaviso(Llama('delphi_symbols', ['path', Dprp, 'mode', 'summary'])));
  var Vacias := Cada(LosQue(Dp['sections'].Lista, function(const S: TJson): Boolean
begin
  Result := not S.Debe('symbols').Algo;
end), function(const S: TJson): string
begin
  Result := S.Debe('section').Txt;
end);
  // un resumen DE VERDAD (con sus simbolos) y sin secciones vacias: una respuesta vacia o el JSON de respaldo no traen
  // 'sections' y pasaban
  Check('S7 un .dpr no sale como secciones VACIAS', (Dp['mode'].Txt = 'summary') and Dp['symbols'].Algo and (Vacias = nil),
    Format('vacias: %s | %s', [Junta(Vacias), Copy(Dp.Txt, 1, 160)]));
  Check('S7b ...sus rutinas salen como simbolos de primer nivel',
    Alguno(Dp['symbols'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('Uno');
end), Copy(Dp.Txt, 1, 240));
  // S10
  var R := Llama('delphi_textedit', ['path', Jaula + '\u\x.md', 'create', True, 'content', '''
    a
    b
    c

    ''']);
  // (EDIT-001 de la 1.20) un ancla de VARIAS lineas en un edit suelto es un BLOQUE, la tanda de una entrada: antes se negaba
  // mandando a edits, y los agentes perdian una llamada cada vez (Hermes 14, Claude 2)
  var MD := Jaula + '\u\x.md';
  R := Llama('delphi_textedit', ['path', MD, 'old', 'a'#10'b', 'new', 'z']);
  Check('S10 un ancla de varias lineas es un bloque: se aplica', not Fallo(R) and
    (Crudo(MD).Replace(#13#10, #10) = 'z'#10'c'#10), Copy(R, 1, 240));
  var Antes := Crudo(PAS);
  var R2 := Llama('delphi_edit', ['path', PAS, 'old', 'begin'#10'end;', 'new', 'x']);
  // negado por SU motivo, el bloque que no esta: cualquier negativa menos la del ancla multilinea pasaba tambien con una de
  // jaula o de lectura (revisor de baterias de la 1.27)
  Check('S10b ...y el gemelo Pascal igual: un bloque (este no esta: negado, nada escrito)', Rechazado(R2) and
    Es(R2, SR_PATCH_BLOCK_MISSING_FMT) and not Es(R2, SR_PATCH_ANCHOR_MULTILINE) and (Crudo(PAS) = Antes), Copy(R2, 1, 240));
end;

initialization
  Apunta('round36', 'test_round36', TRound36);

end.
