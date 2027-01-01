unit Bat.ChangesetAtline129;

{ 1.29 (EH1 del revisor del paisaje): el commit de un changeset recoloca el atline de cada paso por lo que los
  de antes cambiaron por encima en SU fichero. Dos huecos medidos el 7-nov-2026 en vivo:

    C1 un create del mismo lote se tomaba por lineas metidas delante: delete-line atline=2 de un fichero que el
       lote crea iba a la linea 5 ("x.txt has 3") y el lote entero se deshacia
    C2 el atline no seguia a un move: lo apilado sobre el destino de un move no se recolocaba por las ediciones
       de antes del move sobre el origen, y el ancla caia en otra linea

  Y uno del 30-dic-2026, medido con la 1.40.0 al usar la tool en este repo: donde cayo un paso se sacaba de comparar el fichero de
  antes con el de despues, y lo insertado que acaba como lo que venia detras se tomaba por lo de antes. El paso siguiente escribia
  sobre lo que acababa de poner el primero, contestando OK. La misma regla mueve las entradas de "edits":

    C4 changeset: editar la 2 metiendo dos lineas, la primera igual que la 3, y quitar la 3
    C5 edits de delphi_textedit y de delphi_edit: lo mismo, con occurrence y toline
    C6 dos lineas iguales seguidas: quitar una y editar la otra
    C7 un ancla sin atline, unica en el fichero de antes, y un paso anterior del lote que mete otra linea igual: el preview
       decia ready y el commit se negaba (EDIT-077), cuando las anclas son las del fichero de antes (31-dic-2026)

  De tests\python\test_changeset_atline_129.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TChangesetAtline129 = class(TPrueba)
  strict private
    function Lote(Ops: TJSONArray): string;
  public
    procedure Mide; override;
  end;

function TChangesetAtline129.Lote(Ops: TJSONArray): string;
begin
  var R := Llama('delphi_changeset', ['command', 'begin']);
  var Cid: string;
  if R.Contains('CHANGESET ') then
    Cid := (R.Split(['CHANGESET '])[1]).Split([' '])[0]
  else
    Cid := '';
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'ops', Ops]);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  Result := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
end;

procedure TChangesetAtline129.Mide;
begin
  Arranca([], 60);
  var X := Jaula + '\x.txt';
  var R := Lote(Lista([Obj(['kind', 'create', 'path', X, 'content', 'uno'#13#10#13#10'tres'#13#10]),
    Obj(['kind', 'delete-line', 'path', X, 'atline', 2])]));
  var Hay: string;
  if Existe(X) then
    Hay := Crudo(X)
  else
    Hay := '';
  Check('C1 create + delete-line atline=2 del mismo fichero: se aplica en la linea 2 de lo creado. ROJO contra ' +
      '958be0fe: iba a la 5 y el lote se deshacia', Abre(R, SN_CHANGESET_COMMITTED_FMT) and (Hay = 'uno'#13#10'tres'#13#10),
    Dice([Copy(R, 1, 240), Hay]));
  var A := Jaula + '\a.txt';
  var B := Jaula + '\b.txt';
  EscribeCrudo(A, 'l1'#13#10'l2'#13#10'l3'#13#10'l4'#13#10);
  R := Lote(Lista([Obj(['kind', 'edit', 'path', A, 'old', 'l1', 'new', 'l1'#13#10'extra']), Obj(['kind', 'move', 'path', A, 'dest', B]),
    Obj(['kind', 'edit', 'path', B, 'old', 'l3', 'new', 'L3', 'atline', 3])]));
  if Existe(B) then
    Hay := Crudo(B)
  else
    Hay := '';
  Check('C2 lo apilado sobre el destino de un move se recoloca por lo de antes del move. ROJO contra 958be0fe',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and (Hay = 'l1'#13#10'extra'#13#10'l2'#13#10'L3'#13#10'l4'#13#10),
    Dice([Copy(R, 1, 240), Hay]));
  // C3 (revisor de regresiones de la 1.29): la ruta que un move deja libre es OTRO fichero; un create del mismo lote en ella
  // no mueve las lineas del que se fue (con la identidad heredada, el atline=5 de D iba a la 4)
  var C := Jaula + '\c.txt';
  var D := Jaula + '\d.txt';
  EscribeCrudo(C, 'a1'#13#10'a2'#13#10'a3'#13#10'a4'#13#10'a5'#13#10);
  R := Lote(Lista([Obj(['kind', 'move', 'path', C, 'dest', D]), Obj(['kind', 'create', 'path', C, 'content', 'x1'#13#10'x2'#13#10]),
    Obj(['kind', 'delete-line', 'path', C, 'atline', 1, 'old', 'x1']), Obj(['kind', 'delete-line', 'path', D, 'atline', 5, 'old', 'a5'])]));
  var HayC: string;
  if Existe(C) then
    HayC := Crudo(C)
  else
    HayC := '';
  var HayD: string;
  if Existe(D) then
    HayD := Crudo(D)
  else
    HayD := '';
  Check('C3 move C->D, create C y quitar una linea de cada uno: cada atline en su fichero',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and (HayC = 'x2'#13#10) and (HayD = 'a1'#13#10'a2'#13#10'a3'#13#10'a4'#13#10),
    Dice([Copy(R, 1, 240), HayC, HayD]));
  // C4
  var K := Jaula + '\k.txt';
  EscribeCrudo(K, 'uno'#13#10'dos'#13#10'fin'#13#10'tres'#13#10);
  R := Lote(Lista([Obj(['kind', 'edit', 'path', K, 'old', 'dos', 'new', 'dos'#13#10'fin'#13#10'otro']),
    Obj(['kind', 'delete-line', 'path', K, 'atline', 3, 'old', 'fin'])]));
  Hay := Crudo(K);
  Check('C4 lo insertado se parece a lo que venia detras: se quita la linea de antes, no la nueva. ROJO contra 1.40.0',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and (Hay = 'uno'#13#10'dos'#13#10'fin'#13#10'otro'#13#10'tres'#13#10), Dice([Copy(R, 1, 240), Hay]));
  // C5
  EscribeCrudo(K, 'uno'#13#10'dos'#13#10'fin'#13#10'tres'#13#10'cuatro'#13#10);
  R := Llama('delphi_textedit', ['path', K, 'edits', Lista([Obj(['old', 'dos', 'new', 'dos'#10'fin'#10'otro']),
    Obj(['old', 'fin', 'occurrence', 1, 'toline', 4, 'new', 'FIN'])])]);
  Hay := Crudo(K);
  Check('C5 edits de delphi_textedit: el rango empieza en la linea de antes y no se come lo recien escrito. ROJO contra 1.40.0',
    Hay = 'uno'#13#10'dos'#13#10'fin'#13#10'otro'#13#10'FIN'#13#10'cuatro'#13#10, Dice([Copy(R, 1, 240), Hay]));
  var P := Jaula + '\UTanda.pas';
  var Cabeza := 'unit UTanda;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'procedure Uno;'#13#10'begin'#13#10'  try'#13#10 +
    '    Dos;'#13#10;
  var Pie := '  end;'#13#10'end;'#13#10#13#10'end.'#13#10;
  EscribeCrudo(P, Cabeza + '  except'#13#10'    Tres;'#13#10 + Pie);
  R := Llama('delphi_edit', ['path', P, 'edits', Lista([Obj(['old', '    Dos;', 'new', '    Dos;'#10'  except'#10'    Otro;']),
    Obj(['old', '  except', 'occurrence', 1, 'delete', True])])]);
  Hay := Crudo(P);
  Check('C5 ...y en delphi_edit, con delete. ROJO contra 1.40.0', Hay = Cabeza + '  except'#13#10'    Otro;'#13#10'    Tres;'#13#10 + Pie,
    Dice([Copy(R, 1, 240), Cola(Hay, 90)]));
  // C6
  EscribeCrudo(K, 'a'#13#10'x'#13#10'x'#13#10'b'#13#10);
  R := Lote(Lista([Obj(['kind', 'delete-line', 'path', K, 'atline', 2, 'old', 'x']),
    Obj(['kind', 'edit', 'path', K, 'old', 'x', 'new', 'Y', 'atline', 3])]));
  Hay := Crudo(K);
  Check('C6 dos lineas iguales seguidas, quitar la primera y editar la segunda: cada una la suya. ROJO contra 1.40.0',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and (Hay = 'a'#13#10'Y'#13#10'b'#13#10), Dice([Copy(R, 1, 240), Hay]));
  // C7
  EscribeCrudo(K, 'uno'#13#10'dos'#13#10'tres'#13#10'cuatro'#13#10);
  R := Lote(Lista([Obj(['kind', 'edit', 'path', K, 'old', 'uno', 'new', 'uno'#13#10'tres']),
    Obj(['kind', 'edit', 'path', K, 'old', 'cuatro', 'new', 'tres'#13#10'cuatro']),
    Obj(['kind', 'edit', 'path', K, 'old', 'tres', 'new', 'TRES'])]));
  Hay := Crudo(K);
  Check('C7 un ancla unica en el fichero de antes va a su linea aunque un paso anterior meta otras iguales. ROJO contra 1.40.0',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and (Hay = 'uno'#13#10'tres'#13#10'dos'#13#10'TRES'#13#10'tres'#13#10'cuatro'#13#10),
    Dice([Copy(R, 1, 240), Hay]));
  EscribeCrudo(P, Cabeza + '  except'#13#10'    Tres;'#13#10 + Pie);
  R := Lote(Lista([Obj(['kind', 'edit', 'path', P, 'old', '    Dos;', 'new', '    Tres;'#13#10'    Dos;']),
    Obj(['kind', 'edit', 'path', P, 'old', '    Tres;', 'new', '    raise;'])]));
  Hay := Crudo(P);
  Check('C7 ...y en un fuente de Delphi: el codigo que se copia arriba y se cambia abajo. ROJO contra 1.40.0',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and
    (Hay = Cabeza.Replace('    Dos;', '    Tres;'#13#10'    Dos;') + '  except'#13#10'    raise;'#13#10 + Pie),
    Dice([Copy(R, 1, 240), Cola(Hay, 110)]));
end;

initialization
  Apunta('changeset_atline_129', 'changeset: atline tras create y move (1.29)', TChangesetAtline129);

end.
