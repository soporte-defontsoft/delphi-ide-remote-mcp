unit Bat.AnclaBloque120;

{ EDIT-001 de la 1.20: un edit SUELTO con un ancla de VARIAS lineas se negaba
  ("el ancla de un edit suelto es UNA linea... mandalo en edits"), cuando el motor
  ya sabia aplicar un bloque en una entrada de edits. Medido en el historial de
  Hermes el 16-oct: 14 veces (10 con el 27B, 4 con Flash Next; 12 salieron en la
  llamada siguiente), y Claude dos veces el mismo dia: una llamada perdida cada
  vez. Ahora la suelta con un bloque es la tanda de una entrada
  (Lsp.Patch.TandaDeUnBloque), en las dos gemelas.

    B1 delphi_edit, old de 3 lineas + new: aplicado, bytes CP1252 intactos
       (ROJO en produccion: EDIT-001)
    B2 delphi_textedit, lo mismo en un .md (ROJO: EDIT-001)
    B3 delete:true con un bloque: el bloque se quita
    B4 un bloque que aparece dos veces: negado sin escribir; con atline (la linea
       donde empieza) se cambia ESE
    B5 toline con un bloque: EDIT-020 (o el bloque o el rango), nada escrito
    B6 un bloque que no esta: negado con la linea que falta, nada escrito
    B7 el control: el edit de UNA linea sigue su camino de siempre (EDIT-087)

  De tests\python\test_ancla_bloque_120.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LA_CRLF = #13#10;

type
  TAnclaBloque120 = class(TPrueba)
  strict private
    PASSRC: string;
    function Pas(const Nombre: string): string;
    function ElTexto(const P: string): string;
  public
    procedure Mide; override;
  end;

function TAnclaBloque120.Pas(const Nombre: string): string;
begin
  var P := Jaula + '\' + Nombre + '.pas';
  EscribeCrudo(P, AAnsi(PASSRC.Replace('UBloque', Nombre)));
  Result := P;
end;

function TAnclaBloque120.ElTexto(const P: string): string;
begin
  Result := DeAnsi(Crudo(P));
end;

procedure TAnclaBloque120.Mide;
begin
  // su fixture es CP1252, con su acento en las anclas: en otra ANSI no mide (r5-L4)
  SoloEnLa1252;
  PASSRC := string.Join(LA_CRLF, ['unit UBloque;', '', 'interface', '', 'implementation', '', 'procedure Uno;', 'begin',
    '  Writeln(''gestoría'');', '  X := 1;', 'end;', '', 'procedure Dos;', 'begin', '  X := 1;', 'end;', '', 'procedure Tres;',
    'begin', '  X := 1;', 'end;', '', 'end.', '']);
  Arranca([], 180);
  var P := Pas('UB1');
  var R := Llama('delphi_edit', ['path', P, 'old', 'begin'#10'  Writeln(''gestoría'');'#10'  X := 1;', 'new',
    'begin'#10'  Writeln(''gestoría moderna'');'#10'  X := 2;']);
  var B := Crudo(P);
  Check('B1 delphi_edit con un ancla de 3 lineas: aplicado, CP1252 intacto', not Fallo(R) and
    B.Contains('Writeln(''gestoría moderna'');'#13#10'  X := 2;') and (Veces('X := 1;', B) = 2), Copy(R, 1, 400));
  var Md := Jaula + '\notas.md';
  EscribeCrudo(Md, 'uno'#13#10'dos'#13#10'tres'#13#10'cuatro'#13#10);
  R := Llama('delphi_textedit', ['path', Md, 'old', 'dos'#10'tres', 'new', 'DOS']);
  Check('B2 delphi_textedit con un ancla de 2 lineas: aplicado, CRLF intacto', not Fallo(R) and
    (Crudo(Md) = 'uno'#13#10'DOS'#13#10'cuatro'#13#10), Copy(R, 1, 400));
  P := Pas('UB3');
  R := Llama('delphi_edit', ['path', P, 'old', '''
    procedure Dos;
    begin
      X := 1;
    end;
    ''', 'delete', True]);
  Check('B3 delete:true con un bloque: el bloque se quita', not Fallo(R) and not ElTexto(P).Contains('procedure Dos;') and
    ElTexto(P).Contains('procedure Tres;'), Copy(R, 1, 400));
  P := Pas('UB4');
  var Antes := Crudo(P);
  R := Llama('delphi_edit', ['path', P, 'old', 'begin'#10'  X := 1;'#10'end;', 'new', 'begin'#10'  X := 9;'#10'end;']);
  // la negativa del BLOQUE ambiguo (EDIT-015): la de una linea (EDIT-077) tambien dice atline (revisor de baterias,
  // 18-oct-2026)
  Check('B4 un bloque repetido: negado (EDIT-015), nada escrito, y dice como desempatar',
    Es(R, SR_PATCH_BLOCK_AMBIGUOUS_FMT) and (Crudo(P) = Antes) and (R.Contains('atline') or R.Contains('occurrence')),
    Copy(R, 1, 400));
  // su begin, 1-based
  var N := IndexStr('procedure Tres;', ElTexto(P).Split([LA_CRLF])) + 2;
  R := Llama('delphi_edit', ['path', P, 'old', 'begin'#10'  X := 1;'#10'end;', 'new', 'begin'#10'  X := 9;'#10'end;', 'atline',
    N]);
  var T := ElTexto(P);
  Check('B4b ...con atline (la linea donde empieza) cambia ESE y solo ese', not Fallo(R) and (Veces('X := 9;', T) = 1) and
    (T.IndexOf('X := 9;') > T.IndexOf('procedure Tres;')), Copy(R, 1, 400));
  P := Pas('UB5');
  Antes := Crudo(P);
  R := Llama('delphi_edit', ['path', P, 'old', 'procedure Dos;'#10'begin', 'new', 'x', 'toline', 16]);
  Check('B5 toline con un bloque: EDIT-020, nada escrito', Rechazado(R) and Es(R, SR_RANGE_WITH_BLOCK) and (Crudo(P) = Antes),
    Copy(R, 1, 400));
  P := Pas('UB6');
  Antes := Crudo(P);
  R := Llama('delphi_edit', ['path', P, 'old', 'procedure Dos;'#10'begin'#10'  Y := 7;', 'new', 'x']);
  Check('B6 un bloque que no esta: negado con la linea que falta, nada escrito', Rechazado(R) and R.Contains('Y := 7;') and
    (Crudo(P) = Antes), Copy(R, 1, 400));
  // B4t-B6t (revisor de baterias, 18-oct-2026): el gemelo, delphi_textedit, con los mismos casos (comparten motor; B4-B6 solo
  // los media delphi_edit)
  var Md2 := Jaula + '\gemelo.md';
  var Src2 := 'uno'#13#10'begin'#13#10'X'#13#10'end'#13#10'medio'#13#10'begin'#13#10'X'#13#10'end'#13#10'fin'#13#10;
  EscribeCrudo(Md2, Src2);
  R := Llama('delphi_textedit', ['path', Md2, 'old', 'begin'#10'X'#10'end', 'new', 'begin'#10'Y'#10'end']);
  Check('B4t delphi_textedit, un bloque repetido: negado (EDIT-015), nada escrito', Es(R, SR_PATCH_BLOCK_AMBIGUOUS_FMT) and
    (Crudo(Md2) = Src2), Copy(R, 1, 400));
  R := Llama('delphi_textedit', ['path', Md2, 'old', 'uno'#10'begin', 'new', 'x', 'toline', 5]);
  Check('B5t delphi_textedit, toline con un bloque: EDIT-020, nada escrito', Es(R, SR_RANGE_WITH_BLOCK) and
    (Crudo(Md2) = Src2), Copy(R, 1, 400));
  R := Llama('delphi_textedit', ['path', Md2, 'old', 'medio'#10'begin'#10'ZETA-QUE-FALTA', 'new', 'x']);
  Check('B6t delphi_textedit, un bloque que no esta: negado con la linea que falta, nada escrito', Rechazado(R) and
    R.Contains('ZETA-QUE-FALTA') and (Crudo(Md2) = Src2), Copy(R, 1, 400));
  P := Pas('UB7');
  R := Llama('delphi_edit', ['path', P, 'old', '  Writeln(''gestoría'');', 'new', '  Writeln(''otra'');']);
  Check('B7 el control: un edit de UNA linea, su camino de siempre (EDIT-087)', Abre(R, SK_EDIT_ESCRITO_EN_FMT) and
    Crudo(P).Contains('Writeln(''otra'');'), Copy(R, 1, 300));
end;

initialization
  Apunta('ancla_bloque_120', 'un edit suelto con un ancla de varias lineas es un bloque 120 (EDIT-001)', TAnclaBloque120);

end.
