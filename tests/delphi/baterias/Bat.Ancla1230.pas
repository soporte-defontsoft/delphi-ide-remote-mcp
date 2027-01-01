unit Bat.Ancla1230;

{ A15 de la 1.23: que una linea ES la de un ancla lo dice UNA regla, la misma en
  delphi_edit, delphi_textedit, las anclas de bloque y las tandas. Eran tres: el
  ancla de una linea de Pascal contaba el final exacto y la de texto y los
  bloques lo recortaban (E2); el U+FFFD de un ancla se negaba antes de buscar y
  solo en delphi_edit (E3); el mismo hecho tenia dos codigos (E4); y una entrada
  de tanda sin desempate cuya ancla se repetia en el fichero de antes de la tanda
  se aplicaba donde quedase unica (P2).

    A1 delphi_edit: un ancla de una linea sin los blancos de DETRAS de su linea
       casa y escribe, como en textedit y en un bloque (ROJO hasta la 1.23)
    A2 (guarda) la misma linea en textedit y como bloque de delphi_edit: casa
    A3 occurrence cuenta con esa regla: "  foo;  " es la ocurrencia 1 de "foo;"
       (ROJO hasta la 1.23: contaba la siguiente)
    A4 delphi_edit sobre una linea que LLEVA U+FFFD de verdad (un UTF-8): escribe
       (ROJO hasta la 1.23: EDIT-061 antes de buscar)
    A5 un ancla con U+FFFD que no esta: la negativa lo dice, en las dos tools
       (ROJO hasta la 1.23 en textedit)
    A6 un fragment con U+FFFD que su linea lleva: escribe (ROJO hasta la 1.23: EDIT-005)
    A7 textedit: el ancla repetida y el atline que no es ninguna, con los codigos
       de delphi_edit, EDIT-077 y EDIT-062 (ROJO hasta la 1.23: TEXT-009 y TEXT-002)
    A8 una tanda (las dos tools): la entrada 2 sin desempate y su ancla dos veces
       en el fichero de ANTES: se niega, nada escrito (ROJO hasta la 1.23: APPLIED,
       la 2 caia en la otra)
    A9 (guarda) la misma tanda con occurrence en la 2: escribe las dos
    A10 (guarda) una entrada cuya ancla la crea la anterior (no esta antes): escribe

  De tests\python\test_ancla_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TAncla1230 = class(TPrueba)
  strict private
    function Fichero(const Nombre: string; const LasLineas: TArray<string>): string;
    function LasLineas(const Ruta: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TAncla1230.Fichero(const Nombre: string; const LasLineas: TArray<string>): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  EscribeCrudo(Ruta, AUtf8(string.Join(#13#10, LasLineas) + #13#10));
  Result := Ruta;
end;

function TAncla1230.LasLineas(const Ruta: string): TArray<string>;
begin
  Result := DeUtf8(Crudo(Ruta)).Split([#13#10]);
end;

procedure TAncla1230.Mide;
begin
  var PAS: TArray<string> := ['unit U;', 'interface', 'implementation', 'procedure P;', 'begin', '  foo := 1;  ',
    '  bar := 2;', 'end;', 'end.'];
  var DUP: TArray<string> := ['unit U;', 'interface', 'implementation', '  x := 1;', '  y := 2;', '  x := 1;', 'end.'];
  Arranca([], 300);
  var P := Fichero('a1.pas', PAS);
  var R := Llama('delphi_edit', ['path', P, 'old', 'foo := 1;', 'new', 'foo := 10;']);
  Check('A1 delphi_edit: un ancla sin los blancos de detras de su linea casa y escribe', not Fallo(R) and
    (LasLineas(P)[5] = '  foo := 10;'), Dice([Copy(R, 1, 300), LasLineas(P)[5]]));
  P := Fichero('a2.txt', PAS);
  R := Llama('delphi_textedit', ['path', P, 'old', 'foo := 1;', 'new', 'foo := 10;']);
  var P2 := Fichero('a2.pas', PAS);
  var R2 := Llama('delphi_edit', ['path', P2, 'old', 'foo := 1;'#10'bar := 2;', 'new', 'foo := 10;'#10'bar := 20;']);
  Check('A2 (guarda) la misma linea en textedit y como bloque de delphi_edit: casa', not Fallo(R) and
    (LasLineas(P)[5] = '  foo := 10;') and not Fallo(R2) and Iguales(Tajada(LasLineas(P2), 5, 7), ['foo := 10;', 'bar := 20;']),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Junta(Tajada(LasLineas(P2), 5, 7))]));
  P := Fichero('a3.pas', ['unit U;', 'implementation', 'procedure X;', 'begin', '  foo;  ', '  foo;', 'end;', 'end.']);
  R := Llama('delphi_edit', ['path', P, 'edits', EnJson(Lista([Obj(['old', 'foo;', 'new', 'bar;', 'occurrence', 1])]))]);
  Check('A3 occurrence cuenta con esa regla: "  foo;  " es la ocurrencia 1 de "foo;"', not Fallo(R) and
    Iguales(Tajada(LasLineas(P), 4, 6), ['  bar;', '  foo;']), Dice([Copy(R, 1, 300), Junta(Tajada(LasLineas(P), 4, 6))]));
  P := Fichero('a4.pas', ['unit U;', 'interface', '// a'#$FFFD'b', 'implementation', 'end.']);
  R := Llama('delphi_edit', ['path', P, 'old', '// a'#$FFFD'b', 'new', '// ab']);
  Check('A4 delphi_edit sobre una linea que LLEVA U+FFFD de verdad: escribe', not Fallo(R) and (LasLineas(P)[2] = '// ab'),
    Dice([Copy(R, 1, 300), LasLineas(P)[2]]));
  P := Fichero('a5.pas', ['unit U;', 'interface', '// Gestión', 'implementation', 'end.']);
  R := Llama('delphi_edit', ['path', P, 'old', '// Gesti'#$FFFD'n', 'new', 'x']);
  P2 := Fichero('a5.txt', ['uno', 'Gestión', 'dos']);
  R2 := Llama('delphi_textedit', ['path', P2, 'old', 'Gesti'#$FFFD'n', 'new', 'x']);
  Check('A5 un ancla con U+FFFD que no esta: la negativa lo dice, en las dos tools, sin escribir',
    Todos([R, R2], function(const X: string): Boolean
begin
  Result := Rechazado(X) and Es(X, SN_ANCLA_LLEVA_FFFD);
end) and (LasLineas(P)[2] = '// Gestión') and (LasLineas(P2)[1] = 'Gestión'), Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  P := Fichero('a6.pas', ['unit U;', 'interface', 'const S = ''a'#$FFFD'b'';', 'implementation', 'end.']);
  R := Llama('delphi_edit', ['path', P, 'edits', EnJson(Lista([Obj(['fragment', 'a'#$FFFD'b', 'new', 'ab', 'atline', 3])]))]);
  Check('A6 un fragment con U+FFFD que su linea lleva: escribe', not Fallo(R) and (LasLineas(P)[2] = 'const S = ''ab'';'),
    Dice([Copy(R, 1, 300), LasLineas(P)[2]]));
  P := Fichero('a7.txt', DUP);
  R := Llama('delphi_textedit', ['path', P, 'old', 'x := 1;', 'new', 'x := 3;']);
  R2 := Llama('delphi_textedit', ['path', P, 'old', 'x := 1;', 'new', 'x := 3;', 'atline', 5]);
  Check('A7 textedit: el ancla repetida y el atline que no es ninguna, con los codigos de delphi_edit',
    Es(R, SR_EDIT_ANCLA_NO_UNICA_FMT) and Es(R2, SR_EDIT_LINEA_ESTA_ESE_ANCLA_FMT) and Iguales(LasLineas(P), DUP + ['']),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  var Filas1: TArray<TArray<string>> := [
    ['delphi_edit', 'pas'],
    ['delphi_textedit', 'txt']];
  for var Fila in Filas1 do
  begin
    var Tool := Fila[0];
    var Ext := Fila[1];
    P := Fichero('a8.' + Ext, DUP);
    R := Llama(Tool, ['path', P, 'edits', EnJson(Lista([Obj(['old', 'x := 1;', 'new', 'x := 2;', 'occurrence', 2]),
      Obj(['old', 'x := 1;', 'new', 'x := 9;'])]))]);
    Check(Format('A8 %s: una entrada sin desempate con su ancla dos veces en el fichero de ANTES: se niega', [Tool]),
      Rechazado(R) and Es(R, SR_PATCH_ANCLA_REPETIDA_FMT) and R.Contains('lines 4, 6') and Iguales(LasLineas(P), DUP + ['']),
      Dice([Copy(R, 1, 300), Junta(LasLineas(P))]));
    // el suyo: no depende de lo que dejo A8
    P := Fichero('a9.' + Ext, DUP);
    R := Llama(Tool, ['path', P, 'edits', EnJson(Lista([Obj(['old', 'x := 1;', 'new', 'x := 2;', 'occurrence', 2]),
      Obj(['old', 'x := 1;', 'new', 'x := 9;', 'occurrence', 1])]))]);
    Check(Format('A9 (guarda) %s: la misma tanda con occurrence en la 2 escribe las dos', [Tool]), not Fallo(R) and
      (LasLineas(P)[3] = '  x := 9;') and (LasLineas(P)[5] = '  x := 2;'), Dice([Copy(R, 1, 300), Junta(LasLineas(P))]));
    P := Fichero('a10.' + Ext, DUP);
    R := Llama(Tool, ['path', P, 'edits', EnJson(Lista([Obj(['old', 'y := 2;', 'new', 'z := 5;']),
      Obj(['old', 'z := 5;', 'new', 'z := 6;'])]))]);
    Check(Format('A10 (guarda) %s: el ancla de la entrada 2 la crea la 1: escribe', [Tool]), not Fallo(R) and
      (LasLineas(P)[4] = '  z := 6;'), Dice([Copy(R, 1, 300), Junta(LasLineas(P))]));
  end;
end;

initialization
  Apunta('ancla_1230', 'una regla para la linea de un ancla, A15 de la 1.23', TAncla1230);

end.
