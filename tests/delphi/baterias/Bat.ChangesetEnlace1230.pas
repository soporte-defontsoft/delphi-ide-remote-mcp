unit Bat.ChangesetEnlace1230;

{ changeset delete de un ENLACE: no copia su destino (A18-M1 de la 1.23).

  delphi_changeset delete respalda el contenido ACTUAL en la papelera antes de
  borrar (GuardaContenidoActual), y para un symlink/junction TFile.Copy SEGUIRIA
  el enlace al DESTINO. MEDIDO contra el build 376c42a (scratchpad sonda_a18): ese
  delete ya NO llega a copiar; la puerta de staging (WriteTargetDenied) resuelve
  el enlace y, si su destino real sale de las raices, lo niega con GUARD-001 ANTES
  de apilarlo: el op no entra y no se copia nada. A18-M1 quedo cerrado con la
  unificacion de la puerta de escritura de la principal, no hace falta arreglo.
  Esta bateria VIGILA que siga cerrado (su mutante: que WriteTargetDenied dejara
  de resolver el enlace). Borrar un enlace COMO enlace es del operador
  (delphi_delete); por el changeset, un enlace que sale se niega.

  V201 de la 1.25, MEDIDO: un enlace que NO sale se borraba, y si el lote fallaba
  despues el deshacer lo devolvia como FICHERO con el contenido de su destino,
  diciendo ROLLBACK COMPLETE byte for byte: la foto guarda bytes. Delete y move de
  un enlace se niegan al apilar (CHSET-036), tambien el colgante.

  Necesita modo desarrollador (crear un symlink de fichero); si no, NOTA.

    A1 (A18-M1) changeset delete de un symlink a FUERA: el STAGE lo niega (GUARD-001,
       SR_JAIL_LINK_FMT) y el contenido de fuera NO entra en la papelera   [vigila lo cerrado]
    A2 (guarda) changeset delete de un .txt NORMAL: se compromete
    A3 (V201) changeset delete de un symlink a un .txt de DENTRO: CHSET-036, y el enlace
       y su DESTINO siguen
    A4 (V201) move del mismo enlace y delete de uno colgante: CHSET-036
    A5 (guarda) delphi_delete, que SI lo borra como enlace, no toca su destino

  De tests\python\test_changeset_enlace_1230.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TChangesetEnlace1230 = class(TPrueba)
  strict private
    function Cs(const Kw: array of const): string;
    procedure BorraCs(out ASale1: string; out ASale2: string; const Path: string);
    function FugaEnPapelera: Boolean;
    function PuedeSymlink(const Link: string; const Target: string): Boolean;
  public
    procedure Mide; override;
  end;

function TChangesetEnlace1230.Cs(const Kw: array of const): string;
begin
  Result := Llama('delphi_changeset', Kw, 120);
end;

procedure TChangesetEnlace1230.BorraCs(out ASale1: string; out ASale2: string; const Path: string);
begin
  var I := IdDeChangeset(Cs(['command', 'begin']));
  var St := Cs(['command', 'stage', 'id', I, 'kind', 'delete', 'path', Path]);
  Cs(['command', 'preview', 'id', I]);
  var Cm := Cs(['command', 'commit', 'id', I]);
  // no-op si ya se commiteo; limpia si fallo
  Cs(['command', 'rollback', 'id', I]);
  ASale1 := St;
  ASale2 := Cm;
end;

function TChangesetEnlace1230.FugaEnPapelera: Boolean;
begin
  for var P in LosQue(Ficheros(Jaula, '*', True), function(const F: string): Boolean
    begin
      Result := F.Contains('\' + PAPELERA + '\');
    end) do
  begin
    try
      if TFile.Exists(P) and Crudo(P).Contains('SECRETO_A18') then
        Exit(True);
    except
    end;
  end;
  Result := False;
end;

function TChangesetEnlace1230.PuedeSymlink(const Link: string; const Target: string): Boolean;
begin
  try
    Exige(Symlink(Link, Target), 'el enlace simbolico');
    Exit(EsEnlace(Link));
  except
    Exit(False);
  end;
end;

procedure TChangesetEnlace1230.Mide;
begin
  var Fuera := OtraCarpeta('changeset-enlace-1230-fuera');
  Arranca([], 300);
  EscribeDos(Fuera + '\secret.txt', 'SECRETO_A18 ' + StringOfChar('x', 40));
  // sin modo desarrollador: el salto, por fin(sin_checks=) y no por un rojo de "0 checks" (revisor de baterias de la 1.27)
  var SIN: string := '';
  var Link := Jaula + '\enlace.txt';
  if not PuedeSymlink(Link, Fuera + '\secret.txt') then
    SIN := 'no se puede crear un symlink de fichero (modo desarrollador apagado): A18-M1 no se mide'
  else
  begin
    var St: string;
    var Cm: string;
    BorraCs(St, Cm, Link);
    // el STAGE lo niega por GUARD-001 (el enlace real sale): afirmarlo, no solo "no se commiteo" (revisor A18-M1)
    Check('A1 (A18-M1) delete de un symlink a FUERA: el STAGE lo niega (GUARD-001), nada de fuera en la papelera, el ' +
        'enlace sigue', Abre(St, SR_JAIL_LINK_FMT) and not FugaEnPapelera and EstaElNombre(Link), Copy(St, 1, 300));
    var Normal := Jaula + '\normal.txt';
    EscribeDos(Normal, 'contenido normal'#10);
    BorraCs(St, Cm, Normal);
    Check('A2 (guarda) changeset delete de un .txt normal: se compromete', Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
      not Existe(Normal), Copy(Cm, 1, 300));
    var Dentro := Jaula + '\dentro-real.txt';
    EscribeDos(Dentro, 'dentro'#10);
    var Linkdentro := Jaula + '\enlace-dentro.txt';
    Exige(Symlink(Linkdentro, Dentro), 'el enlace simbolico');
    BorraCs(St, Cm, Linkdentro);
    Check('A3 (V201) delete de un symlink a DENTRO: CHSET-036, y siguen el enlace y su destino',
      Abre(St, SR_CHANGESET_ES_UN_ENLACE_FMT) and EsEnlace(Linkdentro) and Existe(Dentro), Copy(St, 1, 300));
    var I := IdDeChangeset(Cs(['command', 'begin']));
    var Mv := Cs(['command', 'stage', 'id', I, 'kind', 'move', 'path', Linkdentro, 'dest', Jaula + '\movido.txt']);
    var Colgante := Jaula + '\colgante.txt';
    Exige(Symlink(Colgante, Jaula + '\no-esta.txt'), 'el enlace simbolico');
    var Co := Cs(['command', 'stage', 'id', I, 'kind', 'delete', 'path', Colgante]);
    Cs(['command', 'rollback', 'id', I]);
    Check('A4 (V201) move de un symlink y delete de uno colgante: CHSET-036', Abre(Mv, SR_CHANGESET_ES_UN_ENLACE_FMT) and
      Abre(Co, SR_CHANGESET_ES_UN_ENLACE_FMT), Dice([Copy(Mv, 1, 200), Copy(Co, 1, 200)]));
    var R := Llama('delphi_delete', ['path', Linkdentro], 60);
    Check('A5 (guarda) delphi_delete lo borra como enlace y su destino sigue', not EstaElNombre(Linkdentro) and Existe(Dentro),
      Copy(R, 1, 300));
  end;
  if SIN <> '' then
    NoMide(SIN);
end;

initialization
  Apunta('changeset_enlace_1230', 'changeset delete no copia el destino de un enlace, A18-M1 de la 1.23', TChangesetEnlace1230);

end.
