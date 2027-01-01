unit Bat.ChangesetResumen1193;

{ El resumen del preview de un changeset con operaciones sin resolver (CHSET-024)
  culpaba siempre al ANCLA: "anchor NOT FOUND or AMBIGUOUS ... stage it again
  correctly (with atline ...)". Hermes (informe 1938b sobre la 1.19.2, 15-oct): un
  delete de un .pas se niega en el preview - a proposito: borrar y volver a crear el
  mismo fichero en el lote es un plan valido, y al apilar no se ve lo que viene
  despues - y su entrada nombra delphi_delete, pero el resumen le recetaba anclas y
  atline. Lo mismo con los de delete-line (una linea que no existe, que no es la
  nombrada). Ahora el resumen dice que cada entrada da su causa, y las nombra.
  (Desde V19, 1.23, un .pas se borra por changeset como cualquier fichero: la causa
  que no es el ancla en K1 es ahora un fichero de solo lectura.)

    K1 delete de un fichero +R: la entrada da SU causa (el atributo) y el resumen
       remite a la causa de cada entrada, sin culpar al ancla (ROJO en produccion)
    K2 delete-line con atline fuera del fichero: lo mismo (ROJO)
    C1 control: un edit con un ancla que no esta sigue sin resolver y el resumen sigue
       diciendo como apilarla bien (unstage, atline); y su entrada dice lo que delphi_edit
       diria del mismo ancla, con la pista (era 'NOT FOUND' a secas: forma 1 de la 1.26)
    C2 un ancla que esta dos veces: la negativa de delphi_edit con las lineas (EDIT-077; era
       'AMBIGUOUS (set atline)')
    C3 un atline que no es ninguna de las lineas del ancla: la de delphi_edit, con las
       lineas donde esta (EDIT-062; era 'NOT FOUND')

  De tests\python\test_changeset_resumen_1193.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NUEVO = 'each one says why';

type
  TChangesetResumen1193 = class(TPrueba)
  strict private
    function Ancla(const R: string): string;
    function Cs(const Kw: array of const): string;
    function AbreUna: string;
  public
    procedure Mide; override;
  end;

function TChangesetResumen1193.Ancla(const R: string): string;
begin
  var Ops := TJson.De(R)['operations'];
  if Ops.Algo then
    Result := Ops.Debe('[0]')['anchor'].Txt
  else
    Result := '';
end;

function TChangesetResumen1193.Cs(const Kw: array of const): string;
begin
  Result := Llama('delphi_changeset', Kw, 120);
end;

function TChangesetResumen1193.AbreUna: string;
begin
  var R := Cs(['command', 'begin']);
  // por su forma, el lector de la casa: split('CHANGESET ') a mano (revisor de baterias de la 1.27)
  Result := IdDeChangeset(R);
end;

procedure TChangesetResumen1193.Mide;
var
  R: string;
begin
  var Unidad := Jaula + '\UBorra1193.pas';
  var Texto_ := Jaula + '\notas.txt';
  EscribeCrudo(Unidad, 'unit UBorra1193;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  EscribeCrudo(Texto_, 'uno'#13#10'dos'#13#10);
  var Doble := Jaula + '\doble.txt';
  EscribeCrudo(Doble, 'uno'#13#10'uno'#13#10);
  Arranca([], 120);
  // (revisor de baterias, 18-oct-2026) el resumen de CHSET-024 es hoy un texto FIJO: lo que mide cada caso es la causa en el
  // "anchor" de SU entrada (medido el 18-oct: "line 9 does not exist (notas.txt has 2)", "NOT FOUND"). El texto viejo ya no
  // esta en el catalogo: su "not in" pasaba siempre
  var Cid := AbreUna;
  SoloLectura(Unidad, True);
  try
    Cs(['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', Unidad]);
    R := Cs(['command', 'preview', 'id', Cid]);
  finally
    SoloLectura(Unidad, False);
  end;
  Check('K1 delete de un fichero +R: la entrada da su causa (el atributo) y el resumen remite a la causa de cada entrada',
    Es(R, SN_CHANGESET_PREVIEW_BAD) and Abre(Ancla(R), SR_SOLO_LECTURA_ATRIBUTO_FMT) and R.Contains(NUEVO),
    Copy(R, 1, 900));
  Cs(['command', 'rollback', 'id', Cid]);
  Cid := AbreUna;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'delete-line', 'path', Texto_, 'atline', 9]);
  R := Cs(['command', 'preview', 'id', Cid]);
  Check('K2 delete-line con atline fuera del fichero: el resumen remite a la causa, sin culpar al ancla',
    Es(R, SN_CHANGESET_PREVIEW_BAD) and R.Contains(NUEVO) and Ancla(R).Contains('line 9 does not exist') and
    not Ancla(R).Contains('NOT FOUND'), Copy(R, 1, 900));
  Cs(['command', 'rollback', 'id', Cid]);
  Cid := AbreUna;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Texto_, 'old', 'no esta', 'new', 'x']);
  R := Cs(['command', 'preview', 'id', Cid]);
  Check('C1 control: un ancla que no esta sigue sin resolver, y el resumen dice como apilarla bien',
    Es(R, SN_CHANGESET_PREVIEW_BAD) and R.Contains('unstage') and R.Contains('atline') and
    Abre(Ancla(R), SR_ANCLA_NO_ESTA_FMT), Copy(R, 1, 900));
  Cs(['command', 'rollback', 'id', Cid]);
  Cid := AbreUna;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Doble, 'old', 'uno', 'new', 'x']);
  R := Cs(['command', 'preview', 'id', Cid]);
  Check('C2 un ancla que esta dos veces: la negativa de delphi_edit, con sus lineas (EDIT-077)',
    Abre(Ancla(R), SR_EDIT_ANCLA_NO_UNICA_FMT) and Ancla(R).Contains('1, 2'), Copy(R, 1, 900));
  Cs(['command', 'rollback', 'id', Cid]);
  Cid := AbreUna;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Texto_, 'old', 'uno', 'new', 'x', 'atline', 2]);
  R := Cs(['command', 'preview', 'id', Cid]);
  // decia "Actual occurrences: 1", que se leia como una cuenta (Haiku sobre la r9 de la 1.38)
  Check('C3 un atline que no es la linea del ancla: la negativa de delphi_edit, con donde esta (EDIT-062)',
    Abre(Ancla(R), SR_EDIT_LINEA_ESTA_ESE_ANCLA_FMT) and Ancla(R).Contains('on line(s) 1 ') and
    not Ancla(R).Contains('occurrences'), Copy(R, 1, 900));
  Cs(['command', 'rollback', 'id', Cid]);
end;

initialization
  Apunta('changeset_resumen_1193', 'changeset: el resumen del preview remite a la causa de cada entrada 1.19.3 (Hermes 1938b)',
    TChangesetResumen1193);

end.
