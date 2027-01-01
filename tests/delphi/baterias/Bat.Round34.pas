unit Bat.Round34;

{ E2E battery: la familia de TANDAS, ahora que tiene un solo motor.

  Las dos tools de escritura compartian 132 y 140 lineas con un 78% identico.
  Ese duplicado es lo que hizo que el bug de "occurrence" -resolver la ocurrencia
  contra el fichero YA MUTADO, escribir en la linea equivocada y contestar OK-
  tuviera que arreglarse dos veces... y dejara una TERCERA puerta abierta: las
  anclas de BLOQUE, que pasaban por otra funcion.

  Con Lsp.Patch.AplicaTanda las tres puertas son una. Esta bateria la vigila:

    B1  occurrence de BLOQUE dentro de una tanda cae en el bloque correcto
        aunque una entrada anterior haya movido las lineas
    B2  ...y en las dos tools, que es lo que el motor unico garantiza
    B3  un bloque que ANADE lineas desplaza las ocurrencias pendientes (antes
        la rama de bloque salia por Continue justo antes del arrastre, asi que
        no desplazaba nada)
    B4  la tanda devuelve ECO DE VERIFICACION: lo que hay en disco despues,
        no solo el ancla que pediste
    B5  todo-o-nada sigue intacto tras el refactor
    B6  una estructura que se abre en una entrada y se cierra en otra no avisa;
        si el fichero FINAL queda roto, la tanda avisa una vez
    B7  occurrence cuenta sin la sangria, igual en las dos tools (9-oct-2026:
        delphi_edit casaba "la linea TERMINA en el ancla" y escribia otra)
    B7b la guarda de sangria: un ancla que TRAE sangria y la linea que elige
        occurrence con otra -> negativa con las candidatas, en las dos tools
    B8  un ancla con MAS sangria que su linea unica casa (no hay eleccion)
    B9  un ancla que solo su sangria hacia unica se niega, suelta y en tanda
    B10 delphi_edit: el final de la linea tampoco cuenta (A15 de la 1.23): casa y escribe

  De tests\python\test_round34.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOK = 'r34';

type
  TRound34 = class(TPrueba)
  strict private
    function Semilla: string;
    function Unidad: string;
  public
    procedure Mide; override;
  end;

function TRound34.Semilla: string;
begin
  Result := '''
    cabecera
    MARCA
    alfa
    beta
    medio uno
    alfa
    beta
    medio dos
    alfa
    beta
    final

    ''';
end;

function TRound34.Unidad: string;
begin
  Result := '''
    unit UEstructura;

    interface

    implementation

    procedure Uno;
    begin
    end;

    end.

    ''';
end;

procedure TRound34.Mide;
var
  Acerto: Boolean;
  Ext: string;
  F: string;
  I: Integer;
  R: string;
  Tool: string;
begin
  var Exedir := Base + '\srv';
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R34]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  var Proc := ArrancaHttp(Port, nil);
  var Cli: TCliente := Cliente(Port, TOK, 120, 'r34');
  // Tres bloques IDENTICOS de dos lineas, separados. Una entrada previa mete lineas ANTES de todos ellos, para que las
  // ocurrencias se muevan.
  var Filas1: TArray<TArray<string>> := [
    ['delphi_textedit', '.md'],
    ['delphi_edit', '.pas']];
  for var Fila in Filas1 do
  begin
    Tool := Fila[0];
    Ext := Fila[1];
    // delphi_edit exige un fuente Delphi: se usa el mismo contenido pero con extension .pas, que para anclas de bloque da
    // igual.
    F := Jaula + '\' + 'tanda' + Ext;
    Escribe(F, Semilla, Ansi);
    // El caso que MUERDE no es mover lineas: es que una entrada anterior cambie CUANTOS bloques casan. Al sustituir el primero
    // quedan dos, y quien recuenta sobre el fichero ya mutado no encuentra un tercero - o peor, cae en otro. Resolviendo
    // contra el ORIGINAL, el tercero sigue siendo el tercero.
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', 'alfa'#10'beta', 'new', 'PRIMERO-1'#10'PRIMERO-2',
      'occurrence', 1]), Obj(['old', 'alfa'#10'beta', 'new', 'TERCERO-1'#10'TERCERO-2', 'occurrence', 3])]))]);
    var LasLineas := Cada(Texto(F).Split([#10]), function(L: string): string
begin
  Result := L;
end);
    // el tercero es el que precede a 'final'
    try
      I := IndexStr('final', LasLineas);
      Acerto := (LasLineas[I - 2] = 'TERCERO-1') and (LasLineas[I - 1] = 'TERCERO-2');
    except
      Acerto := False;
    end;
    Check(Format('B1/B2 %s: occurrence de BLOQUE cae en el 3o aunque una entrada anterior moviera las lineas', [Tool]), Acerto,
      Format('quedo: %s | respuesta: %s', [Junta(LasLineas), Copy(R, 1, 160)]));
    Check(Format('B3 %s: el 1o se sustituyo y el 2o (el del medio) sigue intacto', [Tool]),
      MatchStr('PRIMERO-1', LasLineas) and (Length(LosQue(LasLineas, function(const X: string): Boolean
begin
  Result := X = 'alfa';
end)) = 1) and (Length(LosQue(LasLineas, function(const X: string): Boolean
begin
  Result := X = 'beta';
end)) = 1), Format('quedo: %s', [Junta(LasLineas)]));
    // linea y texto del disco, en LA forma de una cita (Lsp.Mascara.CitaDeLinea, 4-oct-2026)
    Check(Format('B4 %s: la tanda devuelve ECO de lo que hay en disco, no solo el ancla', [Tool]), R.Contains('->') and
      R.Contains('3|PRIMERO-1') and R.Contains('9|TERCERO-1'), Copy(R, 1, 200));
    // el eco sale con UN separador de linea: mezclaba el CRLF de AppendLine con el LF del mensaje que lo envuelve
    // (26-sep-2026)
    Check(Format('B4b %s: el eco no mezcla CRLF con LF', [Tool]), not R.Contains(#13) and (Veces(#10, R) >= 3),
      Copy(R, 1, 120));
    // B3d (revisor de baterias, 18-oct-2026): B3 decia vigilar que un bloque que AÑADE lineas desplaza las ocurrencias
    // pendientes, pero su tanda cambia 2 lineas por 2 (Delta 0: el arrastre ni corre). Aqui el primero se hace TRES lineas y,
    // detras, la 3a: con el arrastre quitado, la 3a cae una linea antes (en el 2o bloque) y el eco y el disco lo dicen
    Escribe(F, Semilla, Ansi);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', 'alfa'#10'beta', 'new', 'UNO-1'#10'UNO-2'#10'UNO-3',
      'occurrence', 1]), Obj(['old', 'alfa'#10'beta', 'new', 'TRES-1'#10'TRES-2', 'occurrence', 3])]))]);
    LasLineas := Cada(Texto(F).Split([#10]), function(L: string): string
begin
  Result := L;
end);
    try
      I := IndexStr('final', LasLineas);
      Acerto := Iguales(Tajada(LasLineas, I - 2, I), ['TRES-1', 'TRES-2']) and
        Iguales(Tajada(LasLineas, IndexStr('medio uno', LasLineas) + 1, IndexStr('medio dos', LasLineas)), ['alfa', 'beta']);
    except
      Acerto := False;
    end;
    Check(Format('B3d %s: un bloque que AÑADE lineas no descoloca la ocurrencia de detras (cae en la 3a, el 2o intacto)',
      [Tool]), Acerto, Format('quedo: %s | respuesta: %s', [Junta(LasLineas), Copy(R, 1, 160)]));
  end;
  // B5
  F := Jaula + '\atomico.md';
  Escribe(F, Semilla, Ansi);
  var Antes := Crudo(F);
  R := Llama('delphi_textedit', ['path', F, 'edits',
    EnJson(Lista([Obj(['old', 'cabecera', 'new', 'CAMBIADA']),
    Obj(['old', 'esta linea no existe en ninguna parte', 'new', 'x'])]))]);
  Check('B5 todo-o-nada: la tanda con una entrada mala se deshace entera', Es(R, SR_PATCH_EDITS_ROLLED_FMT), Copy(R, 1, 160));
  Check('B5b ...y el fichero vuelve byte a byte', Crudo(F) = Antes, 'el fichero cambio');
  // B6 La ESTRUCTURA de una unidad se juzga sobre el fichero ENTERO al acabar la tanda (2.5 de la 1.18.0): una entrada abre un
  // (* y la siguiente lo cierra; a mitad de tanda el end. quedaba DENTRO del comentario y la auditoria de cada entrada avisaba
  // de BROKEN STRUCTURE de un fichero que acaba bien.
  F := Jaula + '\UEstructura.pas';
  EscribeDos(F, Unidad);
  R := Llama('delphi_edit', ['path', F, 'edits',
    EnJson(Lista([Obj(['old', 'procedure Uno;', 'new', '(* apartado un rato'#10'procedure Uno;']),
    Obj(['old', 'end;', 'new', 'end;'#10'*)'])]))]);
  var Txt := Texto(F);
  Check('B6 una tanda que abre un (* en una entrada y lo cierra en la siguiente: aplicada, sin aviso de BROKEN STRUCTURE',
    Abre(R, SN_PATCH_EDITS_OK_FMT) and Txt.Contains('(* apartado') and Txt.Contains('*)') and
    not Es(R, SN_EDIT_ESTRUCTURA_ROTA_END_FMT) and not Es(R, SN_EDIT_ESTRUCTURA_ROTA_ULTIMA), Copy(R, 1, 300));
  // ...y cuando el fichero FINAL queda sin su end. (el (* se abre y nadie lo cierra: el end. queda dentro), la tanda NO se
  // escribe y vuelve entera (EDIT-133 desde la 1.29: se escribia y lo decia despues EDIT-085)
  EscribeDos(F, Unidad);
  var DeAntes := Crudo(F);
  R := Llama('delphi_edit', ['path', F, 'edits',
    EnJson(Lista([Obj(['old', 'procedure Uno;', 'new', '(* apartado un rato'#10'procedure Uno;']),
    Obj(['old', 'interface', 'new', 'interface'#10'// nada'])]))]);
  Check('B6b ...y si el fichero FINAL queda sin su end. (el (* no se cierra), la tanda se niega (EDIT-133) y el fichero ' +
      'vuelve como estaba', Rechazado(R) and Es(R, SR_EDIT_SIN_END_FINAL_FMT) and (Crudo(F) = DeAntes), Copy(R, 1, 400));
  // B7 (medido el 9-oct-2026): anclas que solo difieren en la SANGRIA. La descripcion promete que la sangria no cuenta;
  // delphi_edit casaba "la linea TERMINA en el ancla" (la sangria del ancla contaba como minima) y la ocurrencia 2 del ancla
  // de 4 espacios era la linea de 6: la tanda escribio en silencio la linea equivocada. delphi_textedit acertaba. Las dos
  // tools, la misma tanda, el mismo resultado byte a byte.
  var Filas2: TArray<TArray<string>> := [
    ['delphi_textedit', '.md'],
    ['delphi_edit', '.pas']];
  for var Fila in Filas2 do
  begin
    Tool := Fila[0];
    Ext := Fila[1];
    F := Jaula + '\' + 'sangrias' + Ext;
    EscribeCrudo(F, 'a'#13#10'  X := 1;'#13#10'    X := 1;'#13#10'      X := 1;'#13#10'b'#13#10);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '  X := 1;', 'new', '  X := 10;', 'occurrence', 1]),
      Obj(['old', '    X := 1;', 'new', '    X := 20;', 'occurrence', 2])]))]);
    Check(Format('B7 %s: occurrence cuenta sin la sangria - la 2 es la segunda linea, no la tercera', [Tool]),
      Crudo(F) = 'a'#13#10'  X := 10;'#13#10'    X := 20;'#13#10'      X := 1;'#13#10'b'#13#10,
      Dice([Copy(R, 1, 300), Crudo(F)]));
    // B7b (David, 9-oct-2026): el mismo fallo girado. Un ancla de 6 espacios con occurrence 1: contando sin sangria es la
    // linea de 2. No se escribe en la "probable" (la de 6, que casa tal cual) ni en la contada: negativa con las dos
    // candidatas citadas, para contestar con atline. Sin la guarda escribia la de 2 espacios contestando APPLIED
    var Orig7b := 'a'#13#10'  X := 1;'#13#10'    X := 1;'#13#10'      X := 1;'#13#10'b'#13#10;
    EscribeCrudo(F, Orig7b);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '      X := 1;', 'new', '      X := 30;', 'occurrence',
      1])]))]);
    Check(Format('B7b %s: ancla con sangria y la linea de occurrence con otra: negativa (EDIT-121) con las dos ' +
        'candidatas (2 y 4), sin escribir nada', [Tool]), Es(R, SR_PATCH_OCCURRENCE_SANGRIA_FMT) and
      R.Contains('2|  X := 1;') and R.Contains('4|      X := 1;') and R.Contains('line 4 = occurrence 3') and
      (Crudo(F) = Orig7b), Dice([Copy(R, 1, 500), Crudo(F)]));
    // B7c: el REINTENTO que aconseja la negativa (occurrence: 3), con una entrada ANTERIOR en la tanda (David, 9-oct-2026).
    // occurrence cuenta el fichero de antes de la tanda y se arrastra: (i) si la anterior quita una linea, (ii) o anade OTRA
    // coincidencia encima, la 3 sigue siendo la de 6 espacios y se escribe ESA; (iii) si la anterior quita la PROPIA
    // coincidencia, se niega y no se escribe nada
    var Retry: TFunc<TJSONObject> := function: TJSONObject
      begin
        Result := Obj(['old', '      X := 1;', 'new', '      X := 30;', 'occurrence', 3]);
      end;
    EscribeCrudo(F, Orig7b);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', 'a', 'delete', True]), Retry()]))]);
    Check(Format('B7c %s (i): el reintento con occurrence 3 tras una entrada que quita una linea: la de 6 espacios', [Tool]),
      Crudo(F) = '  X := 1;'#13#10'    X := 1;'#13#10'      X := 30;'#13#10'b'#13#10, Dice([Copy(R, 1, 300), Crudo(F)]));
    EscribeCrudo(F, Orig7b);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', 'a', 'new', 'a'#10'        X := 1;']), Retry()]))]);
    Check(Format('B7c %s (ii): ...tras una entrada que anade OTRA coincidencia encima: la misma de 6 espacios, no la nueva',
      [Tool]), Crudo(F) = 'a'#13#10'        X := 1;'#13#10'  X := 1;'#13#10'    X := 1;'#13#10'      X := 30;'#13#10'b'#13#10,
      Dice([Copy(R, 1, 300), Crudo(F)]));
    EscribeCrudo(F, Orig7b);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '      X := 1;', 'new', '      Z := 1;', 'atline', 4]),
      Retry()]))]);
    // por SU motivo: la occurrence 3, contada sobre el fichero de antes de la tanda, es la linea 4, y la entrada anterior ya
    // la cambio (EDIT-062); cualquier negativa pasaba (revisor de baterias de la 1.27)
    Check(Format('B7c %s (iii): ...tras una entrada que quita la PROPIA coincidencia: negativa, el fichero intacto', [Tool]),
      Rechazado(R) and Es(R, SR_EDIT_LINEA_ESTA_ESE_ANCLA_FMT) and (Crudo(F) = Orig7b), Dice([Copy(R, 1, 300), Crudo(F)]));
    // B7d: el atline de un BLOQUE en una tanda gana (se ignoraba, y con occurrence el bloque se contaba sobre el fichero ya
    // mutado: escribia el PRIMER bloque contestando APPLIED; revisor propio, 9-oct-2026)
    var Orig7d := 'h'#13#10'    A;'#13#10'    B;'#13#10'm'#13#10'    A;'#13#10'    B;'#13#10'f'#13#10;
    EscribeCrudo(F, Orig7d);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '    A;'#10'    B;', 'new', '    A2;'#10'    B2;',
      'occurrence', 1, 'atline', 5])]))]);
    Check(Format('B7d %s: un bloque con atline (y occurrence) en una tanda cae en SU linea, no en el primero', [Tool]),
      Crudo(F) = 'h'#13#10'    A;'#13#10'    B;'#13#10'm'#13#10'    A2;'#13#10'    B2;'#13#10'f'#13#10,
      Dice([Copy(R, 1, 300), Crudo(F)]));
    // B7e: la guarda en un BLOQUE (la sangria de su primera linea con texto); y un bloque que EMPIEZA en una linea en blanco
    // no salta por ella
    EscribeCrudo(F, 'h'#13#10'  A;'#13#10'  B;'#13#10'm'#13#10'      A;'#13#10'      B;'#13#10'f'#13#10);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '      A;'#10'      B;', 'new', '      A2;'#10'      B2;',
      'occurrence', 1])]))]);
    Check(Format('B7e %s: la guarda en un bloque: la occurrence 1 lleva otra sangria -> EDIT-121, line 5 = occurrence 2',
      [Tool]), Es(R, SR_PATCH_OCCURRENCE_SANGRIA_FMT) and R.Contains('line 5 = occurrence 2'), Copy(R, 1, 400));
    var Orig7e := #13#10'  foo;'#13#10'  bar;'#13#10'x'#13#10#13#10'  foo;'#13#10'  bar;'#13#10;
    EscribeCrudo(F, Orig7e);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '    '#10'  foo;'#10'  bar;', 'new',
      #10'  foo2;'#10'  bar2;', 'occurrence', 2])]))]);
    Check(Format('B7e %s: ...un bloque que empieza en una linea en blanco mira la primera con texto: escribe', [Tool]),
      Crudo(F) = #13#10'  foo;'#13#10'  bar;'#13#10'x'#13#10#13#10'  foo2;'#13#10'  bar2;'#13#10,
      Dice([Copy(R, 1, 300), Crudo(F)]));
    // B7f: occurrence con atline no la dispara (atline gana: es explicito)
    EscribeCrudo(F, Orig7b);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '      X := 1;', 'new', '  X := 40;', 'occurrence', 1,
      'atline', 2])]))]);
    Check(Format('B7f %s: occurrence con atline no dispara la guarda: escribe la linea de atline', [Tool]),
      Crudo(F) = 'a'#13#10'  X := 40;'#13#10'    X := 1;'#13#10'      X := 1;'#13#10'b'#13#10,
      Dice([Copy(R, 1, 300), Crudo(F)]));
    // ...y lo DICE: occurrence se ignoraba en silencio (Z2#6 de la 1.35, EDIT-145)
    Check(Format('B7f %s: ...y la respuesta dice que mando atline y que occurrence no se miro (EDIT-145)', [Tool]),
      Es(R, SN_PATCH_DOS_DESEMPATES_FMT) and R.Contains('line 2'), Cola(R, 400));
    // B7g: el mensaje no miente - ninguna candidata, y mas de cinco
    EscribeCrudo(F, 'a'#13#10'  X := 1;'#13#10'  X := 1;'#13#10'b'#13#10);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '      X := 1;', 'new', 'x', 'occurrence', 1])]))]);
    Check(Format('B7g %s: sin ninguna candidata con esa sangria, lo dice (SF_PATCH_SANGRIA_NINGUNA)', [Tool]),
      Es(R, SR_PATCH_OCCURRENCE_SANGRIA_FMT) and R.Contains(SF_PATCH_SANGRIA_NINGUNA.Trim), Copy(R, 1, 400));
    EscribeCrudo(F, 'a'#13#10'  X := 1;'#13#10 + DupeString('      X := 1;'#13#10, 7) + 'b'#13#10);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '      X := 1;', 'new', 'x', 'occurrence', 1])]))]);
    Check(Format('B7g %s: con siete candidatas, cinco y "and 2 more"', [Tool]), R.Contains('line 7 = occurrence 6') and
      not R.Contains('line 8 = occurrence 7') and R.Contains('more: occurrence 7, 8'), Copy(R, 1, 700));
    // B7i: un ancla de UNA linea que acaba en salto (tipica al copiar) la tanda la trata como bloque; la guarda la mide
    // normalizada y dice EDIT-121, no la negativa de un bloque corto (revisor propio)
    EscribeCrudo(F, Orig7b);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', '      X := 1;'#10, 'new', '      X := 30;', 'occurrence',
      1])]))]);
    Check(Format('B7i %s: ancla de una linea con salto final y occurrence: EDIT-121, sin escribir', [Tool]),
      Es(R, SR_PATCH_OCCURRENCE_SANGRIA_FMT) and (Crudo(F) = Orig7b), Copy(R, 1, 400));
  end;
  // B7h: en delphi_textedit un blanco al FINAL casa (su regla recorta las dos puntas): la candidata con la sangria y un
  // espacio detras se nombra
  F := Jaula + '\sangrias.md';
  EscribeCrudo(F, 'a'#13#10'  X := 1;'#13#10'      X := 1; '#13#10);
  R := Llama('delphi_textedit', ['path', F, 'edits',
    EnJson(Lista([Obj(['old', '      X := 1;', 'new', 'x', 'occurrence', 1])]))]);
  Check('B7h delphi_textedit: la candidata con un blanco al final (que su motor casa) se nombra: line 3 = occurrence 2',
    Es(R, SR_PATCH_OCCURRENCE_SANGRIA_FMT) and R.Contains('line 3 = occurrence 2'), Copy(R, 1, 400));
  // B8: un ancla con MAS sangria que su linea, que casa UNA vez: no hay nada que elegir, casa (la sangria no cuenta) y new va
  // con la suya
  F := Jaula + '\mas_sangria.pas';
  EscribeCrudo(F, 'a'#13#10'  Y := 1;'#13#10'b'#13#10);
  R := Llama('delphi_edit', ['path', F, 'old', '      Y := 1;', 'new', '  Y := 2;']);
  Check('B8 delphi_edit: un ancla con mas sangria que su linea unica casa y escribe',
    Crudo(F) = 'a'#13#10'  Y := 2;'#13#10'b'#13#10, Dice([Copy(R, 1, 300), Crudo(F)]));
  // B9: la red. Un ancla que solo su sangria hacia unica (la de un hijo en un form, con la misma propiedad que el padre) ahora
  // casa dos: se NIEGA con sus lineas, suelta y en una tanda sin occurrence, sin tocar el fichero
  F := Jaula + '\red.dfm';
  var Orig9 := 'object F: TF'#13#10'  Caption = ''X'''#13#10'  object P: TP'#13#10'    Caption = ''X'''#13#10'  ' +
      'end'#13#10'end'#13#10;
  EscribeCrudo(F, Orig9);
  R := Llama('delphi_edit', ['path', F, 'old', '    Caption = ''X''', 'new', '    Caption = ''Y''']);
  var R2 := Llama('delphi_edit', ['path', F, 'edits',
    EnJson(Lista([Obj(['old', '    Caption = ''X''', 'new', '    Caption = ''Y'''])]))]);
  // la tanda, por el MISMO motivo que la suelta: con rechazado a secas pasaba cualquier negativa (revisor de baterias de la
  // 1.27)
  Check('B9 un ancla que solo su sangria hacia unica se niega (EDIT-077), suelta y en una tanda, sin tocar nada',
    Es(R, SR_EDIT_ANCLA_NO_UNICA_FMT) and Rechazado(R2) and Es(R2, SR_EDIT_ANCLA_NO_UNICA_FMT) and (Crudo(F) = Orig9),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Crudo(F)]));
  // B10: la sangria fuera y el FINAL tambien (A15 de la 1.23: contaba en el ancla de una linea de Pascal y no en sus bloques
  // ni en delphi_textedit, y EDIT-094 lo decia). Casa y escribe; new va con la suya, como en B8
  F := Jaula + '\final.pas';
  EscribeCrudo(F, 'a'#13#10'  foo;  '#13#10'b'#13#10);
  R := Llama('delphi_edit', ['path', F, 'old', '      foo;', 'new', 'bar;']);
  Check('B10 delphi_edit: los blancos de los dos extremos no cuentan - casa y escribe', not Fallo(R) and
    (Crudo(F) = 'a'#13#10'bar;'#13#10'b'#13#10), Dice([Copy(R, 1, 400), Crudo(F)]));
end;

initialization
  Apunta('round34', 'test_round34', TRound34);

end.
