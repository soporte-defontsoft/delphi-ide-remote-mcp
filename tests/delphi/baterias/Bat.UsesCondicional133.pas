unit Bat.UsesCondicional133;

{ P2 de los revisores de la 1.33: una unidad que el uses lleva SOLO dentro de un condicional no esta puesta.

  Medido el 10-dic-2026 en el sandbox, contra produccion: un form VCL con
  `Vcl.Dialogs ($IFDEF DEBUG), Data.DB($ENDIF);` en el uses de la interfaz; `insert` de un TDataSource no anadio
  nada ni dijo nada (el lector de la unidad junta las ramas: Data.DB "estaba"), y el proyecto compilo en Debug y en
  Release fallo con E2003 'TDataSource'. La casa (UsesConUnidades / LocateEntry) tenia la misma ceguera: adduses
  decia "ya esta". Ahora UnidadSoloEnCondicional (Lsp.ProjectUnits, por EL lector de directivas) lo ve: USES-027,
  nada escrito; el insert lo anota.

    U1 insert de TDataSource con Data.DB solo bajo ($IFDEF DEBUG): la respuesta trae USES-027 (ROJO contra el build
       de las 14:12: callaba)
    U2 delphi_edit adduses Data.DB en ese .pas: USES-027 y el fichero sin tocar (ROJO: "ya estaba")
    U3 control: adduses de una unidad que esta SIN condicional (System.Classes): ya estaba, como siempre
    U4 control: una unidad DETRAS del ($ENDIF) (($IFDEF X) Vcl.ExtCtrls, ($ENDIF) Vcl.StdCtrls): no es condicional
    U5 adduses SIN section (la implementacion) de la unidad que la INTERFAZ lleva solo en el condicional: USES-027
       nombrando la interfaz (medido el 11-dic-2026 recorriendo el dirigido: decia USES-009 "ya esta en la interfaz",
       y en Release no esta; ROJO contra el build del 10-dic 22:54)
    U6 control: a la implementacion, una que la interfaz lleva sin condicional: USES-009 como siempre
    U7 control: a la interfaz, una que la IMPLEMENTACION lleva en un condicional: USES-009 (quitarla de alli) como
       siempre - la implementacion nunca sirve a la interfaz

  De tests\python\test_uses_condicional_133.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TUsesCondicional133 = class(TPrueba)
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TUsesCondicional133.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TUsesCondicional133.Mide;
begin
  var Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 300);
  var D := Raiz + '\P';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PCond', 'dir', D], 300);
  Check('preparacion: proyecto VCL', not Fallo(R), Copy(R, 1, 200));
  var Pas := D + '\UMain.pas';
  var Dfm := D + '\UMain.dfm';
  var T := Crudo(Pas);
  var Cond := StringReplace(T, 'Vcl.Dialogs;', 'Vcl.Dialogs {$IFDEF DEBUG}, Data.DB{$ENDIF};', []);
  Check('preparacion: Data.DB solo bajo {$IFDEF DEBUG} en el uses de la interfaz', Cond <> T, Copy(T, 1, 300));
  EscribeCrudo(Pas, Cond);
  R := Llama('delphi_designer', ['command', 'insert', 'path', Dfm, 'classname', 'TDataSource', 'component', 'DataSource1'],
    300);
  Check('U1 insert de TDataSource con Data.DB solo en DEBUG: la respuesta lo dice (USES-027; ROJO contra el build de ' +
      'las 14:12)', Es(R, SR_USES_EN_CONDICIONAL_FMT) and R.Contains('Data.DB'), Copy(R, 1, 600));
  var Antes := Crudo(Pas);
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'Data.DB', 'section', 'interface']);
  Check('U2 adduses Data.DB: USES-027 y el fichero sin tocar (ROJO: decia que ya estaba)', Rechazado(R) and
    Es(R, SR_USES_EN_CONDICIONAL_FMT) and (Crudo(Pas) = Antes), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'System.Classes', 'section', 'interface']);
  Check('U3 control: una unidad SIN condicional (System.Classes) ya estaba, como siempre', Abre(R, SN_ADDUSES_PRESENT_FMT) and
    (Crudo(Pas) = Antes), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'Data.DB']);
  Check('U5 adduses Data.DB SIN section (la implementacion) con Data.DB solo en DEBUG en la interfaz: USES-027 ' +
      'nombrando la interfaz, y el fichero sin tocar (ROJO contra el build del 10-dic 22:54: USES-009 "ya esta en la ' +
      'interfaz")', Rechazado(R) and Es(R, SR_USES_EN_CONDICIONAL_FMT) and R.Contains('interface uses') and
    (Crudo(Pas) = Antes), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'System.Classes']);
  Check('U6 control: a la implementacion una unidad que la interfaz lleva SIN condicional: USES-009, como siempre',
    Es(R, SN_ADDUSES_PRESENT_OTHER_FMT) and not Es(R, SR_USES_EN_CONDICIONAL_FMT) and (Crudo(Pas) = Antes), Copy(R, 1, 400));
  T := Crudo(Pas);
  var Impl := StringReplace(T, 'implementation'#13#10, 'implementation'#13#10#13#10'uses System.StrUtils {$IFDEF DEBUG}, ' +
      'System.Math{$ENDIF};'#13#10, []);
  Check('preparacion U7: System.Math solo bajo {$IFDEF DEBUG} en el uses de la implementacion', Impl <> T, Cola(T, 200));
  EscribeCrudo(Pas, Impl);
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'System.Math', 'section', 'interface']);
  Check('U7 control: a la interfaz una unidad que la implementacion lleva en un condicional: USES-009 (quitarla de ' +
      'alli), como siempre - la implementacion nunca sirve a la interfaz', Es(R, SN_ADDUSES_PRESENT_OTHER_FMT) and
    not Es(R, SR_USES_EN_CONDICIONAL_FMT) and (Crudo(Pas) = Impl), Copy(R, 1, 400));
  T := Crudo(Pas);
  var Otro := StringReplace(T, 'Vcl.Graphics,', '{$IFDEF X} Vcl.ExtCtrls, {$ENDIF} Vcl.Graphics,', []);
  Check('preparacion U4: una unidad detras de un {$ENDIF}', Otro <> T, Copy(T, 1, 300));
  EscribeCrudo(Pas, Otro);
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'Vcl.Graphics', 'section', 'interface']);
  Check('U4 control: la unidad detras del {$ENDIF} no es condicional: ya estaba', Abre(R, SN_ADDUSES_PRESENT_FMT) and
    (Crudo(Pas) = Otro), Copy(R, 1, 400));
end;

initialization
  Apunta('uses_condicional_133', 'una unidad solo dentro de un condicional del uses no esta puesta (P2, 1.33)',
    TUsesCondicional133);

end.
