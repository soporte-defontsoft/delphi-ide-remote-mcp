unit Bat.InsertTrasEnd1182;

{ B1 rev8 del punto 7 de la 1.18.2: insert rutina-global en una unidad con
  PROSA detras de su 'end.' final - que dcc no lee: el fichero acaba en el
  primer end. - se negaba con EDIT-049 si la prosa decia 'end.' otra vez: la
  frontera exigia UN solo 'end.' en todo el texto. Dos 'end.' en ramas de un
  IFDEF siguen siendo dos finales posibles y se niega (no se sabe cual compila).

    I1 una unidad con prosa y 'end.' detras del final: la rutina entra (ROJO en
       produccion: EDIT-049)
    I2 ...delante del end. final, y la prosa sigue igual
    I3 control: dos 'end.' en ramas de un IFDEF: EDIT-049 y nada escrito

  Y una frontera DENTRO de un condicional (W1 del revisor de cierre, medido): un
  initialization dentro de ($IFDEF DEBUG)..($ENDIF) recibia la rutina DENTRO del
  bloque, y la respuesta decia que estaba en su sitio:
    I4 rutina-global: delante del ($IFDEF DEBUG), fuera del bloque (ROJO en
       produccion: entre el IFDEF y el initialization)
    I5 metodo: su implementacion, tambien delante del ($IFDEF DEBUG)

  De tests\python\test_insert_tras_end_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PROSA = 'Notas: esta unidad se acaba en el end. de arriba; todo esto no lo lee el compilador. Ni este end. tampoco.';
  T2 = 'unit UIfdef;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'{$IFDEF ' +
      'UNO}'#13#10'end.'#13#10'{$ELSE}'#13#10'end.'#13#10'{$ENDIF}'#13#10;
  CODE = 'procedure Nueva;'#10'begin'#10'end;';
  T3 = 'unit UDebug;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TCosa = class'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'var'#13#10'  X: Integer;'#13#10#13#10'{$IFDEF ' +
      'DEBUG}'#13#10'initialization'#13#10'  X := 1;'#13#10'{$ENDIF}'#13#10'end.'#13#10;

type
  TInsertTrasEnd1182 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TInsertTrasEnd1182.Mide;
begin
  var U1 := Jaula + '\UProsa.pas';
  Escribe(U1, 'unit UProsa;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10 + PROSA + #13#10, Ansi);
  var U2 := Jaula + '\UIfdef.pas';
  Escribe(U2, T2, Ansi);
  var U3 := Jaula + '\UDebug.pas';
  Escribe(U3, T3, Ansi);
  Arranca([], 120);
  var R := Llama('delphi_edit', ['path', U1, 'insert', 'rutina-global', 'code', CODE]);
  Check('I1 prosa con "end." detras del end. final: la rutina entra (no EDIT-049)', not Fallo(R) and
    TextoUtf8(U1).Contains('procedure Nueva;'), Copy(R, 1, 300));
  var T := DeUtf8(Crudo(U1));
  Check('I2 ...delante del end. final, y la prosa sigue igual', (0 <= T.IndexOf('procedure Nueva;')) and
    (T.IndexOf('procedure Nueva;') < T.IndexOf('end.'#13#10 + PROSA)) and T.EndsWith(PROSA + #13#10), T);
  R := Llama('delphi_edit', ['path', U2, 'insert', 'rutina-global', 'code', CODE]);
  Check('I3 control: dos end. en ramas de un IFDEF: EDIT-049 y nada escrito', Rechazado(R) and
    Es(R, SR_EDIT_ENCUENTRO_FRONTERA_FINAL_UNIT) and (DeAnsi(Crudo(U2)) = T2), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', U3, 'insert', 'rutina-global', 'code', CODE]);
  T := DeUtf8(Crudo(U3));
  Check('I4 initialization dentro de {$IFDEF DEBUG}: la rutina va DELANTE del IFDEF, fuera del bloque', not Fallo(R) and
    (0 <= T.IndexOf('procedure Nueva;')) and (T.IndexOf('procedure Nueva;') < T.IndexOf('{$IFDEF DEBUG}')),
    Dice([Copy(R, 1, 300), T]));
  R := Llama('delphi_edit', ['path', U3, 'insert', 'metodo', 'inclass', 'TCosa', 'code', 'procedure Hace;'#10'begin'#10'end;']);
  T := DeUtf8(Crudo(U3));
  Check('I5 ...y la implementacion de un metodo, tambien delante del IFDEF', not Fallo(R) and
    (0 <= T.IndexOf('procedure TCosa.Hace;')) and (T.IndexOf('procedure TCosa.Hace;') < T.IndexOf('{$IFDEF DEBUG}')),
    Dice([Copy(R, 1, 300), T]));
end;

initialization
  Apunta('insert_tras_end_1182', 'insert tras el end. final 1182 (B1 rev8)', TInsertTrasEnd1182);

end.
