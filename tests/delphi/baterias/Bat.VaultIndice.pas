unit Bat.VaultIndice;

{ Las instrucciones del vault no mandan a un agente contra el muro (parte de campo del 11-sep-2026). La descripcion de
  vault_create decia "enlaza la nota desde el indice que corresponda"; los agentes leian MEMORY.md, y la guarda de gobierno niega
  todo lo que se escriba ahi: la instruccion pedia algo que el servidor siempre rechaza. Los dos textos tienen que decir lo mismo:
  el indice que SI se puede editar, el que no, y la via humana. De tests\python\test_round27.py (que los dos textos existan, alli dos
  comprobaciones, aqui lo dice el compilador). }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Lsp.Texts;

{ Un indice que no se nombra, se diga como se diga. }
function EsAmbigua(const ATexto: string): Boolean;
begin
  Result := TRegEx.IsMatch(ATexto, '\b(corresponding|appropriate|relevant|right|proper|matching|applicable|suitable)\s+index\b|' +
    '\bwhichever\s+index\b|\bindex\s+(that|which)\s+(applies|corresponds|fits)\b', [roIgnoreCase]);
end;

procedure Bateria;
begin
  var Crear: string := SD_VAULT_CREATE;
  var Negar: string := SR_VAULT_GOVERNANCE;
  Check('la negativa sabe ponerse roja: caza la frase vieja traducida', EsAmbigua('link the note from the corresponding index'));
  Check('create ya no dice "el indice que corresponda" (la frase ambigua)', not EsAmbigua(Crear), Crear);
  Check('create nombra las notas del proyecto como destino de los wikilinks',
    Crear.Contains('project notes') and Crear.Contains('context.md'), Crear);
  Check('create prohibe MEMORY.md explicitamente', Crear.Contains('NOT from MEMORY.md'), Crear);
  Check('create da la via humana (respuesta o delphi_report)', Crear.Contains('delphi_report') and Crear.Contains('a person'), Crear);
  Check('governance refusal ofrece la via humana', Negar.Contains('a person') and Negar.Contains('delphi_report'), Negar);
  Check('governance refusal deja claro que la nota creada vale', Negar.Contains('you created is valid'), Negar);
end;

initialization
  Apunta('round27', 'round27 (vault index protocol)', Bateria);

end.
