unit Bat.CompletionTrigger1211;

{ delphi_completion con un trigger que el motor no anuncia (1.21.1): no
  cambia nada y lo dice. Una letra (S, Z) se ignoraba en silencio y Hermes lo
  leyo como un fallo dos veces. El juez es EL MOTOR: los triggerCharacters de
  su respuesta a initialize (el agente de la 37.0 anuncia . ( < [, medido el
  20-oct-2026), no una lista nuestra.

    T1 trigger "S": triggerNote (LSP-047) con los caracteres que anuncia el motor
    T2 ...y la respuesta es la de sin trigger (lo que la nota afirma, medido)
    T3 sin trigger, ni nota
    T4 trigger "(" (uno de los suyos): ni nota

  T1 es ROJA contra 1.21.0 (pasar su exe como argumento); T2-T4, verdes con las dos.

  De tests\python\test_completion_trigger_1211.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TCompletionTrigger1211 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TCompletionTrigger1211.Mide;
begin
  var P := Jaula + '\comp';
  Arranca([], 600);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Comp', 'dir', P]);
  Check('preparacion: consola Comp', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var DPR := P + '\Comp.dpr';
  var Lineas_: TArray<string> := ['program Comp;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  System.SysUtils;', '', 'begin',
    '  Wri', 'end.'];
  Escribe(DPR, Crlf(string.Join(#10, Lineas_) + #10));
  var POS := Dic(['path', DPR, 'line', IndexStr('  Wri', Lineas_), 'character', Length('  Wri')]);
  var Sin := TJson.De(Llama('delphi_completion', Con(POS, []), 600));
  var ConS := TJson.De(Llama('delphi_completion', Con(POS, ['trigger', 'S']), 600));
  var ConPar := TJson.De(Llama('delphi_completion', Con(POS, ['trigger', '(']), 600));
  var Nota := ConS['triggerNote'];
  // el trigger y la lista de la nota, leidos con su formato del catalogo (la inversa del que la compone): '.' in nota salia
  // siempre, el propio mensaje lleva puntos (revisor de baterias de la 1.27)
  var M := TRegEx.Match(Nota.Txt, PatronDeFormato(SN_COMPLETION_TRIGGER_NO_ES_FMT), [roSingleLine]);
  var Disparos: TArray<string>;
  if M.Success then
    Disparos := Palabras(M.Groups[2].Value)
  else
    Disparos := nil;
  Check('T1 trigger "S": triggerNote con lo que anuncia el motor', Es(Nota.Txt, SN_COMPLETION_TRIGGER_NO_ES_FMT) and
    M.Success and (M.Groups[1].Value = 'S') and MatchStr('.', Disparos) and not MatchStr('S', Disparos),
    Copy(ConS.Txt, 1, 300));
  Check('T2 ...y la respuesta es la de sin trigger', Sin['total'].Algo and (ConS['total'].Txt = Sin['total'].Txt) and
    Iguales(ConS.TextosDe(['items', 'label']), Sin.TextosDe(['items', 'label'])), Dice([Sin['total'].Txt, ConS['total'].Txt]));
  Check('T3 sin trigger, ni nota', Sin['total'].Algo and not Sin.Trae('triggerNote'), Copy(Sin.Txt, 1, 300));
  // ...con una respuesta de completion (sus items): un error daba {} y "ni nota" pasaba (revisor de baterias de la 1.27)
  Check('T4 trigger "(" (uno de los suyos): ni nota', ConPar['items'].EsLista and not ConPar.Trae('triggerNote'),
    Copy(ConPar.Txt, 1, 300));
end;

initialization
  Apunta('completion_trigger_1211', 'completion trigger 1.21.1', TCompletionTrigger1211);

end.
