unit Bat.ChangesetMove127;

{ El move de delphi_changeset por LA regla del move (revisor del paisaje de la 1.27).

  delphi_move juzga un move con MovidoDenegado (Lsp.Guard): la escritura de los dos lados, los lugares
  protegidos y que origen y destino esten en la misma unidad REAL, porque entre volumenes Windows "mueve"
  copiando y borrando (y una copia lee lo que haya detras, un enlace duro incluido). El move de un changeset
  solo preguntaba la escritura del destino y movia con TFile.Move: un segundo emisor de la regla.

  Dos raices en dos VOLUMENES: la jaula (en %TEMP%, C:) y una carpeta unica del sandbox de pruebas en vivo
  (D:), creada y quitada por esta bateria. (Una letra de subst no sirve: es el mismo volumen, y la regla
  compara la unidad REAL, con razon: alli Windows renombra.)

    M1 (control) delphi_move a la otra unidad: negado (la regla de la mudanza)
    M2 el move de un changeset a la otra unidad: negado igual, al apilarlo, y el fichero sigue donde estaba
    M3 ...y otra vez al aplicarlo: un destino de la jaula que entre el preview y el commit pasa a ser un
       junction a la otra unidad, negado en el commit (sin la regla del commit, el fichero se iba)

  De tests\python\test_changeset_move_127.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TChangesetMove127 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TChangesetMove127.Mide;
begin
  // La OTRA unidad, una de disco fija que haya en la maquina (la de Python, el sandbox de pruebas de la casa). Sin ella no hay
  // nada que medir y se DICE
  var Otra := EnOtraUnidad('changeset-move-127');
  var SIN: string := '';
  if Otra = '' then
    SIN := Format('no hay otra unidad de disco fija que la de la jaula (%s): no hay dos volumenes', [Jaula]);
  var A := Jaula + '\a.txt';
  var C := Jaula + '\c.txt';
  var Puente := Jaula + '\puente';
  var Srv: TCliente := nil;
  if SIN = '' then
  begin
    try
      CreaCarpeta(Otra);
      EscribeDos(A, 'a'#10);
      EscribeDos(C, 'c'#10);
      Arranca(['DELPHI_MCP_ROOTS=' + Jaula + ';' + Otra]);
      var R := Llama('delphi_move', ['path', A, 'dest', Otra + '\b.txt']);
      Check('M1 control: delphi_move a otra unidad, negado por la regla de la mudanza', Es(R, SR_MUDANZA_OTRA_UNIDAD_FMT) and
        TFile.Exists(A), Copy(R, 1, 300));
      R := Llama('delphi_changeset', ['command', 'begin']);
      var Cid := IdDeChangeset(R);
      Check('M2 fixture: un changeset abierto', Cid <> '', Copy(R, 1, 200));
      R := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'move', 'path', A, 'dest', Otra + '\b.txt']);
      // AL APILAR, como dice el docstring: con el commit detras de respaldo, quitar la regla del stage (Lsp.Changeset, la del
      // apilado) seguia verde porque la del commit la paraba; M3 mide esa otra (revisor de baterias de la 1.27)
      Check('M2 el move de un changeset a otra unidad: negado por la misma regla al apilarlo, y a.txt donde estaba',
        Es(R, SR_MUDANZA_OTRA_UNIDAD_FMT) and TFile.Exists(A) and not Existe(Otra + '\b.txt'), Copy(R, 1, 400));
      // M3: la regla OTRA VEZ al aplicar. El destino es una carpeta de la jaula al apilar y al ensayar, y entre el preview y
      // el commit pasa a ser un junction a la otra unidad (entre stage y commit pueden pasar 30 minutos): la regla del apilado
      // ya hablo y solo la del commit lo ve
      CreaCarpeta(Puente);
      R := Llama('delphi_changeset', ['command', 'begin']);
      var Cid3 := IdDeChangeset(R);
      R := Llama('delphi_changeset', ['command', 'stage', 'id', Cid3, 'kind', 'move', 'path', C, 'dest', Puente + '\c.txt']);
      var Rp := Llama('delphi_changeset', ['command', 'preview', 'id', Cid3]);
      Check('M3 fixture: apilado y ensayado con el destino DENTRO de la jaula', (Cid3 <> '') and not Fallo(R) and
        not Fallo(Rp), Dice([Copy(R, 1, 200), Copy(Rp, 1, 200)]));
      QuitaCarpeta(Puente);
      var PuenteLeido := Junction(Puente, Otra);
      R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid3]);
      Check('M3 el commit vuelve a juzgar el move: su destino ya es otra unidad (un junction), negado y c.txt donde estaba',
        PuenteLeido and Es(R, SR_MUDANZA_OTRA_UNIDAD_FMT) and TFile.Exists(C) and not Existe(Otra + '\c.txt'), Copy(R, 1, 400));
    finally
      if Srv <> nil then
        Cierra(Srv);
      // el enlace como enlace, nunca lo de detras
      Borra(Puente);
      // fuera de la carpeta de las baterias: solo si esta vacia, como la dejo
      QuitaCarpeta(Otra);
    end;
  end;
  if SIN <> '' then
    NoMide(SIN);
end;

initialization
  Apunta('changeset_move_127', 'el move de un changeset por la regla del move 1.27', TChangesetMove127);

end.
