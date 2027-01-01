unit Bat.UsesClausulaCondicional135;

{ Z2#2 de la revision de la 1.35: un uses ENTERO dentro de un condicional no es un uses de todas las configuraciones.

  Medido el 17-dic-2026 en el sandbox, contra produccion: una unidad con
  `($IFDEF MSWINDOWS) uses System.Classes; ($ENDIF)` en la implementacion; `delphi_edit adduses System.SysUtils`
  la escribio DENTRO del condicional y contesto ADDED: en Linux o Android la unidad no estaria. El lector de la
  clausula (FindUses) veia las ramas de DENTRO (USES-001) y los condicionales de una entrada (USES-027), no el que
  abre la clausula entera. Ahora lo dice (TUsesClause.EnCondicional): anadir, USES-028; una que ya esta en ella esta
  solo en ese condicional, USES-027. Renombrar o quitar una entrada no cambia en que configuraciones esta: sigue.

    C1 adduses a la implementacion con su uses entero bajo ($IFDEF MSWINDOWS): USES-028 y el fichero sin tocar
       (ROJO contra la 1.34: ADDED dentro del condicional)
    C2 adduses de una unidad que esa clausula ya lleva: USES-027 y sin tocar (ROJO: "ya estaba")
    C3 guarda: removeuses de una de sus entradas sigue (REMOVED), y la otra se queda dentro del condicional
    C4 guarda: adduses a la interfaz, sin uses: lo estrena, como siempre
    C5 guarda: a la implementacion, una que la interfaz lleva sin condicional: USES-009, como siempre
    C6 adduses a la implementacion de una que la INTERFAZ lleva en un uses entero bajo condicional: USES-027
       nombrando la interfaz, sin tocar (ROJO: USES-009 "ya esta en la interfaz")
    C7-C9 (L12 de la revision 3 de la 1.35: USES-028 solo lo preguntaba adduses de una unidad) adduses a un .dpr,
       add-unit a un proyecto y add-requires a un paquete, con su clausula entera bajo ($IFDEF): USES-028 y nada
       tocado (ROJO contra el build anterior: escribian dentro del condicional); su texto nombra la clausula por su
       palabra ("the uses clause", "the requires clause": decia "the uses uses", 4D4 de la ronda 4)
    C10-C12 (4L de la ronda 4) una unidad que esa clausula ya lleva, pedida otra vez por adduses al .dpr, add-unit y
       add-requires: USES-027 (solo esta en un condicional) y nada tocado (ROJO: "ya estaba")
    C13 (ronda 5) un requires NORMAL con una entrada dentro de su ($IFDEF): add-requires de ella, USES-027 y nada
       tocado (ROJO: "ya estaba")

  De tests\python\test_uses_clausula_condicional_135.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TUsesClausulaCondicional135 = class(TPrueba)
  strict private
    Ifdef: string;
    Raiz: string;
    procedure Unidad(out ASale1: string; out ASale2: Boolean; out ASale3: string; const Nombre: string; const Seccion: string);
  public
    procedure Mide; override;
  end;

procedure TUsesClausulaCondicional135.Unidad(out ASale1: string; out ASale2: Boolean; out ASale3: string; const Nombre: string; const Seccion: string);
begin
  var R := Llama('delphi_create', ['kind', 'unit', 'name', Nombre, 'dir', Raiz]);
  var Pas := Raiz + '\' + Nombre + '.pas';
  var T := Crudo(Pas);
  var N := StringReplace(T, Seccion + #13#10, Seccion + #13#10#13#10 + Ifdef, []);
  EscribeCrudo(Pas, N);
  ASale1 := Pas;
  ASale2 := not Fallo(R) and (N <> T) and N.Contains(Ifdef);
  ASale3 := Copy(R, 1, 200);
end;

procedure TUsesClausulaCondicional135.Mide;
begin
  // tambien si algo lanza a mitad
  Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 300);
  Ifdef := '{$IFDEF MSWINDOWS}'#13#10'uses'#13#10'  System.Classes, System.Types;'#13#10'{$ENDIF}'#13#10;
  var Pas: string;
  var Ok: Boolean;
  var Info: string;
  Unidad(Pas, Ok, Info, 'UCondImpl', 'implementation');
  Check('preparacion: la implementacion con su uses entero bajo {$IFDEF MSWINDOWS}', Ok, Info);
  var Antes := Crudo(Pas);
  var R := Llama('delphi_edit', ['path', Pas, 'adduses', 'System.SysUtils', 'section', 'implementation']);
  Check('C1 adduses a un uses entero bajo condicional: USES-028 y el fichero sin tocar (ROJO contra la 1.34: ADDED ' +
      'dentro del condicional)', Rechazado(R) and Es(R, SR_USES_CLAUSULA_EN_CONDICIONAL_FMT) and
    R.Contains('System.SysUtils') and (Crudo(Pas) = Antes), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'System.Classes', 'section', 'implementation']);
  Check('C2 adduses de una que esa clausula ya lleva: USES-027 y sin tocar (ROJO: "ya estaba")', Rechazado(R) and
    Es(R, SR_USES_EN_CONDICIONAL_FMT) and (Crudo(Pas) = Antes), Copy(R, 1, 400));
  // las guardas, en una unidad suya: contra la 1.34 C1 escribio en la de arriba, y una guarda tiene que pasar en los dos
  // builds (lo que ya funcionaba)
  Unidad(Pas, Ok, Info, 'UCondGuarda', 'implementation');
  Check('preparacion de las guardas: otra unidad igual', Ok, Info);
  R := Llama('delphi_edit', ['path', Pas, 'removeuses', 'System.Types', 'section', 'implementation']);
  var T := Crudo(Pas);
  Check('C3 guarda: removeuses de una de sus entradas sigue, y la otra se queda dentro del condicional', not Fallo(R) and
    not T.Contains('System.Types') and T.Contains('{$IFDEF MSWINDOWS}'#13#10'uses'#13#10'  System.Classes;') and
    T.Contains('{$ENDIF}'), Dice([Copy(R, 1, 300), Cola(T, 300)]));
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'System.SysUtils', 'section', 'interface']);
  T := Crudo(Pas);
  Check('C4 guarda: adduses a la interfaz, sin uses: la estrena, como siempre', not Fallo(R) and
    (T.IndexOf('System.SysUtils') < T.IndexOf('implementation')), Dice([Copy(R, 1, 300), Copy(T, 1, 300)]));
  Antes := Crudo(Pas);
  R := Llama('delphi_edit', ['path', Pas, 'adduses', 'System.SysUtils', 'section', 'implementation']);
  Check('C5 guarda: a la implementacion, una que la interfaz lleva sin condicional: USES-009, como siempre',
    Es(R, SN_ADDUSES_PRESENT_OTHER_FMT) and not Es(R, SR_USES_CLAUSULA_EN_CONDICIONAL_FMT) and (Crudo(Pas) = Antes),
    Copy(R, 1, 400));
  var Pas2: string;
  Unidad(Pas2, Ok, Info, 'UCondIntf', 'interface');
  Check('preparacion C6: la interfaz con su uses entero bajo {$IFDEF MSWINDOWS}', Ok, Info);
  Antes := Crudo(Pas2);
  R := Llama('delphi_edit', ['path', Pas2, 'adduses', 'System.Classes']);
  Check('C6 adduses a la implementacion de una que la interfaz lleva en un uses entero bajo condicional: USES-027 ' +
      'nombrando la interfaz, sin tocar (ROJO: USES-009 "ya esta en la interfaz")', Rechazado(R) and
    Es(R, SR_USES_EN_CONDICIONAL_FMT) and R.Contains('interface uses') and (Crudo(Pas2) = Antes), Copy(R, 1, 400));
  // C7, C8: un programa con su uses entero bajo condicional
  var PD := Raiz + '\prog';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'RCond', 'dir', PD]);
  var Dpr := PD + '\RCond.dpr';
  var Dproj := PD + '\RCond.dproj';
  T := Crudo(Dpr);
  var N := TRegEx.Create('uses\r\n(.*?;)\r\n', [roSingleLine]).Replace(T,
    '{$$IFDEF MSWINDOWS}'#13#10'uses'#13#10'$1'#13#10'{$$ENDIF}'#13#10, 1);
  EscribeCrudo(Dpr, N);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UNueva', 'dir', PD]);
  Check('preparacion C7-C8: un programa con su uses entero bajo {$IFDEF MSWINDOWS} y una unidad suya', not Fallo(R) and
    (N <> T) and N.Contains('{$IFDEF MSWINDOWS}'#13#10'uses') and Existe(PD + '\UNueva.pas'), Copy(R, 1, 200));
  Antes := Crudo(Dpr);
  var AntesDproj := Crudo(Dproj);
  R := Llama('delphi_edit', ['path', Dpr, 'adduses', 'System.Classes']);
  Check('C7 adduses a un .dpr con su uses entero bajo condicional: USES-028 y sin tocar (ROJO: dentro)', Rechazado(R) and
    Es(R, SR_USES_CLAUSULA_EN_CONDICIONAL_FMT) and (Crudo(Dpr) = Antes) and R.Contains('The uses clause of RCond.dpr') and
    not R.Contains('uses uses'), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', Dpr, 'adduses', 'System.SysUtils']);
  Check('C10 adduses al .dpr de una unidad que ya lleva su uses bajo condicional: USES-027 y sin tocar (ROJO: "ya estaba")',
    Rechazado(R) and Es(R, SR_USES_EN_CONDICIONAL_FMT) and R.Contains('System.SysUtils') and (Crudo(Dpr) = Antes),
    Copy(R, 1, 400));
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', PD + '\UNueva.pas']);
  Check('C8 add-unit a ese proyecto: USES-028, ni el .dpr ni el .dproj tocados (ROJO: dentro)', Rechazado(R) and
    Es(R, SR_USES_CLAUSULA_EN_CONDICIONAL_FMT) and (Crudo(Dpr) = Antes) and (Crudo(Dproj) = AntesDproj) and
    R.Contains('The uses clause of'), Copy(R, 1, 400));
  // C11: la unidad ya en esa clausula (dentro del condicional), pedida otra vez por add-unit
  T := Crudo(Dpr);
  N := StringReplace(T, 'System.SysUtils;', 'System.SysUtils,'#13#10'  UNueva in ''UNueva.pas'';', []);
  EscribeCrudo(Dpr, N);
  Antes := Crudo(Dpr);
  AntesDproj := Crudo(Dproj);
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', PD + '\UNueva.pas']);
  Check('C11 add-unit de una unidad que el uses lleva solo bajo condicional: USES-027, nada tocado (ROJO: "ya estaba")',
    (N <> T) and Rechazado(R) and Es(R, SR_USES_EN_CONDICIONAL_FMT) and R.Contains('UNueva') and (Crudo(Dpr) = Antes) and
    (Crudo(Dproj) = AntesDproj), Copy(R, 1, 400));
  // C9: un paquete con su requires entero bajo condicional
  var KD := Raiz + '\paq';
  R := Llama('delphi_create', ['kind', 'project-package', 'name', 'RPaq', 'dir', KD]);
  var Dpk := KD + '\RPaq.dpk';
  T := Crudo(Dpk);
  N := TRegEx.Create('requires\r\n(.*?;)\r\n', [roSingleLine]).Replace(T,
    '{$$IFDEF MSWINDOWS}'#13#10'requires'#13#10'$1'#13#10'{$$ENDIF}'#13#10, 1);
  EscribeCrudo(Dpk, N);
  Check('preparacion C9: un paquete con su requires entero bajo {$IFDEF MSWINDOWS}', not Fallo(R) and (N <> T) and
    N.Contains('{$IFDEF MSWINDOWS}'#13#10'requires'), Dice([Copy(R, 1, 200), Copy(T, 1, 300)]));
  Antes := Crudo(Dpk);
  R := Llama('delphi_config', ['command', 'add-requires', 'project', Dpk, 'requires', 'vcl']);
  Check('C9 add-requires a ese paquete: USES-028 y sin tocar (ROJO: dentro)', Rechazado(R) and
    Es(R, SR_USES_CLAUSULA_EN_CONDICIONAL_FMT) and (Crudo(Dpk) = Antes) and R.Contains('The requires clause of RPaq.dpk') and
    not R.Contains('requires uses'), Copy(R, 1, 400));
  R := Llama('delphi_config', ['command', 'add-requires', 'project', Dpk, 'requires', 'rtl']);
  Check('C12 add-requires de uno que el requires lleva solo bajo condicional: USES-027 y sin tocar (ROJO: "ya estaba")',
    Antes.Contains('rtl') and Rechazado(R) and Es(R, SR_USES_EN_CONDICIONAL_FMT) and (Crudo(Dpk) = Antes), Copy(R, 1, 400));
  // C13: un requires normal con UNA entrada dentro de su condicional
  var KD2 := Raiz + '\paq2';
  R := Llama('delphi_create', ['kind', 'project-package', 'name', 'RPaq2', 'dir', KD2]);
  var Dpk2 := KD2 + '\RPaq2.dpk';
  T := Crudo(Dpk2);
  N := TRegEx.Create('requires\r\n\s*rtl;').Replace(T, 'requires'#13#10'  rtl{$$IFDEF MSWINDOWS},'#13#10'  vcl{$$ENDIF};', 1);
  EscribeCrudo(Dpk2, N);
  Antes := Crudo(Dpk2);
  R := Llama('delphi_config', ['command', 'add-requires', 'project', Dpk2, 'requires', 'vcl']);
  Check('C13 add-requires de uno que un requires normal lleva solo dentro de su {$IFDEF}: USES-027 y sin tocar (ROJO: ' +
      '"ya estaba")', (N <> T) and N.Contains('vcl{$ENDIF}') and Rechazado(R) and Es(R, SR_USES_EN_CONDICIONAL_FMT) and
    (Crudo(Dpk2) = Antes), Dice([Copy(R, 1, 400), Copy(T, 1, 300)]));
end;

initialization
  Apunta('uses_clausula_condicional_135', 'un uses entero dentro de un condicional no es de todas las configuraciones ' +
      '(Z2#2, 1.35)', TUsesClausulaCondicional135);

end.
