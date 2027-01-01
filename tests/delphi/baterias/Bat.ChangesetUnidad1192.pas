unit Bat.ChangesetUnidad1192;

{ B de la 1.19.2 (Hermes sobre la 1.19.1, informe 115330; medido el 15-oct en
  hermes1191\diagh2077): delphi_changeset movia y borraba un fichero de Delphi como
  un fichero SUELTO, COMMIT COMPLETE y el .dpr roto SIN DECIRLO. La 1.19.2 lo nego al
  apilar (CHSET-033) porque delphi_move y delphi_delete lo hacian ENTERO. Desde V19
  (1.23) las tres mueven y borran como el operador, lo nombrado y nada mas, y las
  tres lo DICEN con la misma nota (Lsp.Mudanzas.NotaDeMudanza): el par partido
  (FILE-051) y lo que aun apunta a lo movido o lo borrado (MOVE-023, FILE-046).

    U1 move de una unidad con form: commit, movida sola, el .dpr igual, y la nota
       (el .dpr y el par partido) - ROJO en produccion (CHSET-033)
    U2 delete de una unidad: preview limpio, commit, borrada; FILE-046 nombra el
       .dpr y FILE-051 el form que queda (ROJO)
    U3 move de un .txt a un destino .pas: commit (ROJO)
    U4 move de un .dfm solo: commit, y el par partido (ROJO)
    U5 move de un .dproj: commit (ROJO)
    U6 move de una unidad a un .txt: commit (ROJO)
    C1 control: move de un .txt: commit, movido
    C2 control: delete de un .txt: commit, borrado
    C3 control: una edicion de un .pas por changeset sigue valiendo
    C4 control: delete + create del MISMO .pas (reescribirlo en su sitio): vale, y
       no es un borrado (sin FILE-046)

  De tests\python\test_changeset_unidad_1192.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TChangesetUnidad1192 = class(TPrueba)
  strict private
    function Cs(const Kw: array of const): string;
    function AbreUna: string;
    procedure Apila(out ASale1: string; out ASale2: string; const Kw: array of const);
    function Nombra(const R: string; const P: string): Boolean;
  public
    procedure Mide; override;
  end;

function TChangesetUnidad1192.Cs(const Kw: array of const): string;
begin
  Result := Llama('delphi_changeset', Kw, 120);
end;

function TChangesetUnidad1192.AbreUna: string;
begin
  var R := Cs(['command', 'begin']);
  // por su forma, el lector de la casa: split('CHANGESET ') a mano (revisor de baterias de la 1.27)
  Result := IdDeChangeset(R);
end;

{ Un changeset de UNA operacion: (respuesta del stage, del commit o ''). }
procedure TChangesetUnidad1192.Apila(out ASale1: string; out ASale2: string; const Kw: array of const);
begin
  var I := AbreUna;
  var St := Llama('delphi_changeset', Une(['command', 'stage', 'id', I], Kw), 120);
  if Rechazado(St) then
  begin
    Cs(['command', 'rollback', 'id', I]);
    ASale1 := St;
    ASale2 := '';
    Exit;
  end;
  Cs(['command', 'preview', 'id', I]);
  ASale1 := St;
  ASale2 := Cs(['command', 'commit', 'id', I]);
end;

{ La nota nombra el fichero p con su ruta entera, como la ensena el servidor. }
function TChangesetUnidad1192.Nombra(const R: string; const P: string): Boolean;
begin
  Result := R.ToLower.Contains(Virtual(Larga(P)).ToLower);
end;

procedure TChangesetUnidad1192.Mide;
begin
  Arranca([], 300);
  // cada caso con SUS ficheros, y los controles primero: en produccion las negativas se ejecutan y la de antes le quitaba al
  // siguiente su fichero
  var D := Jaula + '\P';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'P', 'dir', D], 120);
  var DPR := D + '\P.dpr';
  for var U in ['UFicha', 'UFicha2', 'UFicha3', 'UEdita', 'UEdita2'] do
    Llama('delphi_create', ['kind', 'form-vcl', 'name', U, 'project', DPR], 120);
  for var T in ['ctl.txt', 'notas.txt'] do
    Llama('delphi_textedit', ['path', D + '\' + T, 'create', True, 'content', 'notas'#10]);
  // los controles
  var CTL := D + '\ctl.txt';
  var St: string;
  var Cm: string;
  Apila(St, Cm, ['kind', 'move', 'path', CTL, 'dest', D + '\ctl2.txt']);
  Check('C1 control: move de un .txt: commit y movido', not Fallo(St) and Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
    Existe(D + '\ctl2.txt') and not Existe(CTL), Dice([Copy(St, 1, 200), Copy(Cm, 1, 200)]));
  Apila(St, Cm, ['kind', 'delete', 'path', D + '\ctl2.txt']);
  Check('C2 control: delete de un .txt: commit y borrado', not Fallo(St) and Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
    not Existe(D + '\ctl2.txt'), Dice([Copy(St, 1, 200), Copy(Cm, 1, 200)]));
  var Edita := D + '\UEdita.pas';
  var Linea := ElPrimero(Lineas(TalCual(Edita)), function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('TFormUEdita = class');
end);
  Apila(St, Cm, ['kind', 'edit', 'path', Edita, 'old', Linea, 'new', Linea + '  // editada']);
  Check('C3 control: editar un .pas por changeset sigue valiendo', not Fallo(St) and Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
    TalCual(Edita).Contains('// editada'), Dice([Copy(St, 1, 200), Copy(Cm, 1, 200)]));
  // C4: borrar y volver a crear el MISMO .pas es reescribirlo en su sitio: vale
  var Edita2 := D + '\UEdita2.pas';
  var Nuevo := StringReplace(TalCual(Edita2), 'implementation', '// reescrita'#10'implementation', []);
  var I := AbreUna;
  Cs(['command', 'stage', 'id', I, 'kind', 'delete', 'path', Edita2]);
  Cs(['command', 'stage', 'id', I, 'kind', 'create', 'path', Edita2, 'content', Nuevo]);
  var Pv := Cs(['command', 'preview', 'id', I]);
  Cm := Cs(['command', 'commit', 'id', I]);
  Check('C4 control: delete + create del MISMO .pas en un lote: preview limpio, se aplica y no es un borrado',
    Pv.Contains('"unresolved":0') and Es(Cm, SN_CHANGESET_COMMITTED_FMT) and TalCual(Edita2).Contains('// reescrita') and
    not Es(Cm, SN_REFERENCIAS_A_LO_BORRADO_FMT), Dice([Copy(Pv, 1, 300), Copy(Cm, 1, 400)]));
  var PAS := D + '\UFicha.pas';
  var DFM := D + '\UFicha.dfm';
  var DprAntes := TalCual(DPR);
  var PasAntes := TalCual(PAS);
  var DfmAntes := TalCual(DFM);
  var Nueva := D + '\UFichaNueva.pas';
  Apila(St, Cm, ['kind', 'move', 'path', PAS, 'dest', Nueva]);
  Check('U1 move de una unidad con form: commit, movida SOLA (cabecera igual), el .dpr y el .dfm igual', not Fallo(St) and
    Es(Cm, SN_CHANGESET_COMMITTED_FMT) and (TalCual(Nueva) = PasAntes) and not Existe(PAS) and (TalCual(DFM) = DfmAntes) and
    (TalCual(DPR) = DprAntes), Dice([Copy(St, 1, 300), Copy(Cm, 1, 300)]));
  Check('U1 ...y la nota de delphi_move: el .dpr que aun la lista (MOVE-023) y el par partido (FILE-051)',
    Es(Cm, SN_REFERENCIAS_CRUZAN_FMT) and Nombra(Cm, DPR) and Es(Cm, SN_FILE_PAR_PARTIDO_FMT) and Cm.Contains('UFicha.*'),
    Copy(Cm, 1, 900));
  var Pas2 := D + '\UFicha2.pas';
  I := AbreUna;
  St := Cs(['command', 'stage', 'id', I, 'kind', 'delete', 'path', Pas2]);
  Pv := Cs(['command', 'preview', 'id', I]);
  Cm := Cs(['command', 'commit', 'id', I]);
  Check('U2 delete de una unidad: preview limpio, commit y borrada', not Fallo(St) and Pv.Contains('"unresolved":0') and
    Es(Cm, SN_CHANGESET_COMMITTED_FMT) and not Existe(Pas2), Dice([Copy(Pv, 1, 300), Copy(Cm, 1, 300)]));
  Check('U2 ...FILE-046 nombra el .dpr que aun la lista y FILE-051 el form que se queda',
    Es(Cm, SN_REFERENCIAS_A_LO_BORRADO_FMT) and Nombra(Cm, DPR) and Es(Cm, SN_FILE_PAR_PARTIDO_FMT) and
    Existe(D + '\UFicha2.dfm'), Copy(Cm, 1, 900));
  var TXT := D + '\notas.txt';
  Apila(St, Cm, ['kind', 'move', 'path', TXT, 'dest', D + '\UNotas.pas']);
  Check('U3 move de un .txt a un destino .pas: commit, movido', Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
    Existe(D + '\UNotas.pas') and not Existe(TXT), Copy(Cm, 1, 300));
  var Dfm3 := D + '\UFicha3.dfm';
  Apila(St, Cm, ['kind', 'move', 'path', Dfm3, 'dest', D + '\Otra.dfm']);
  Check('U4 move de un .dfm solo: commit, movido, y el par partido (su unit se queda)', Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
    Existe(D + '\Otra.dfm') and not Existe(Dfm3) and Es(Cm, SN_FILE_PAR_PARTIDO_FMT), Copy(Cm, 1, 600));
  Apila(St, Cm, ['kind', 'move', 'path', D + '\P.dproj', 'dest', D + '\Q.dproj']);
  Check('U5 move de un .dproj: commit, movido', Es(Cm, SN_CHANGESET_COMMITTED_FMT) and Existe(D + '\Q.dproj') and
    not Existe(D + '\P.dproj'), Copy(Cm, 1, 300));
  var Pas3 := D + '\UFicha3.pas';
  Apila(St, Cm, ['kind', 'move', 'path', Pas3, 'dest', D + '\UFicha3.txt']);
  Check('U6 move de una unidad a un nombre que no es de Delphi: commit, movida', Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
    Existe(D + '\UFicha3.txt') and not Existe(Pas3), Copy(Cm, 1, 300));
end;

initialization
  Apunta('changeset_unidad_1192', 'changeset: un fichero de Delphi se mueve y se borra como el operador, y lo dice (B ' +
      'de la 1.19.2, V19)', TChangesetUnidad1192);

end.
