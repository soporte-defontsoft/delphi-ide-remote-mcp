unit Bat.Revisores130;

{ 1.30.0: lo que encontraron los tres revisores del paisaje sobre TODO src (30-nov-2026) y entro como arreglo.

    C1 delphi_changeset move de un fichero a su mismo nombre con otras mayusculas: un renombrado, como delphi_move
       (MismaEntrada); se negaba al apilar (CHSET, "ya existe") y al aplicar
    C2 control: un move a un fichero que existe de verdad (otro) sigue negandose
    P1-P3 las cuentas en singular (MsgCuenta): una tanda de UNA edicion ("1 edit"), un changeset de UNA operacion
       sobre UN fichero, una carpeta con UN fichero en delphi_list dirs=true ("1 file"); salian "1 edits"...

  De tests\python\test_revisores_130.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRevisores130 = class(TPrueba)
  strict private
    function Fichero(const Nombre: string; const ElTexto: string): string;
  public
    procedure Mide; override;
  end;

function TRevisores130.Fichero(const Nombre: string; const ElTexto: string): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  EscribeCrudo(Ruta, AUtf8(ElTexto));
  Result := Ruta;
end;

procedure TRevisores130.Mide;
begin
  Arranca([], 60);
  // C: changeset move de mayusculas
  var Uno := Fichero('nota.txt', 'uno'#13#10);
  var Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  var St := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'move', 'path', Uno, 'dest', Jaula +
    '\NOTA.txt']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  var Cm := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('C1 changeset move a sus otras mayusculas: se renombra, como delphi_move (ROJO antes: ya existe)',
    Es(Cm, SN_CHANGESET_COMMITTED_FMT) and MatchStr('NOTA.txt', Nombres(Jaula)) and not MatchStr('nota.txt', Nombres(Jaula)),
    Dice([Copy(St, 1, 200), Copy(Cm, 1, 200), Junta(Nombres(Jaula))]));
  var Otro := Fichero('otro.txt', 'otro'#13#10);
  Fichero('tercero.txt', 'tres'#13#10);
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  St := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'move', 'path', Otro, 'dest', Jaula +
    '\tercero.txt']);
  Check('C2 control: un move a OTRO fichero que existe se sigue negando al apilar', Rechazado(St) and
    Es(St, SR_CHANGESET_VIRT_DEST_FMT), Copy(St, 1, 200));
  Llama('delphi_changeset', ['command', 'rollback', 'id', Cid]);
  // P: las cuentas en singular
  var Pas := Fichero('Uno.pas', 'unit Uno;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  var R := Llama('delphi_edit', ['path', Pas, 'edits', Lista([Obj(['old', 'interface', 'new', 'interface // uno'])])]);
  Check('P1 una tanda de UNA edicion: "APPLIED 1 edit on" (ROJO antes: 1 edits)', R.Contains('APPLIED 1 edit on'),
    Copy(R, 1, 200));
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Pas, 'old', 'implementation', 'new',
    'implementation // uno']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  Cm := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('P2 un changeset de UNA operacion: "1 operation applied to 1 file"', Cm.Contains('1 operation applied to 1 file.'),
    Copy(Cm, 1, 200));
  var Sola := Jaula + '\sola';
  CreaCarpeta(Sola);
  EscribeDos(Sola + '\a.txt', 'a');
  R := Llama('delphi_list', ['root', Sola, 'dirs', True]);
  Check('P3 delphi_list dirs=true sin subcarpetas y con UN fichero: "but 1 file:"', R.Contains('but 1 file:'), Copy(R, 1, 300));
end;

initialization
  Apunta('revisores_130', 'lo de los revisores del paisaje (1.30)', TRevisores130);

end.
