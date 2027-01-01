unit Bat.MotorSinCarpeta1182;

{ Punto 5 de la 1.18.2 (rondas de la 1.18.1; MEDIDO EN CRUDO el 14-oct con
  sonda_emoji_lsp.py contra DelphiLSP.exe, sin este servidor): en un proyecto
  bajo una carpeta con un caracter mas alla de U+FFFF (un emoji), el MOTOR
  contesta la definicion con la uri SIN carpeta - ("uri":"file:///UEmo.pas"),
  la linea bien -. Este servidor la tomaba por una ruta de fuera y negaba con
  LSP-038 "resolves to a definition OUTSIDE this workspace", que es falso: la
  unidad esta al lado. Ahora se dice lo que pasa (LSP-043).

    E1 delphi_definition en ese proyecto: LSP-043, no LSP-038 (ROJO en
       produccion)
    E2 delphi_references del mismo simbolo: LSP-043 (no una lista con la
       declaracion como homonima de si misma)
    E3 control: el mismo proyecto en una carpeta sin emoji: la definicion sale

  M3 de los revisores de cierre (MEDIDO EN CRUDO el 14-oct con sonda_emoji_diag.py
  contra el DelphiLSP.exe de bin\ que lanza este servidor): bajo esa misma carpeta
  el motor publica una lista de diagnosticos VACIA para un E2003 que esta en el
  fichero, y delphi_diagnostics decia "0 errors" - un limpio falso. En una carpeta
  llana y en una con enye publica el E2003. Ahora se dice (LSP-045) ANTES de
  arrancar un motor para nada, como LSP-035.

    E4 delphi_diagnostics de un .dpr con un E2003 bajo la carpeta con emoji:
       LSP-045, no "0 errors" (ROJO en produccion)
    E5 control: el mismo E2003 en la carpeta sin emoji: errors=1, E2003

  De tests\python\test_motor_sin_carpeta_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  UNIDAD = 'unit UEmo;'#13#10#13#10'interface'#13#10#13#10'function Doble(N: Integer): ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Doble(N: Integer): Integer;'#13#10'begin'#13#10'  ' +
      'Result := N * 2;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  TMotorSinCarpeta1182 = class(TPrueba)
  strict private
    procedure Proyecto(out ASale1: string; out ASale2: Integer; out ASale3: Integer; const Srv: TCliente; const Dir: string);
    function DiagnosticsConError(const Srv: TCliente; const Dpr: string): string;
  public
    procedure Mide; override;
  end;

procedure TMotorSinCarpeta1182.Proyecto(out ASale1: string; out ASale2: Integer; out ASale3: Integer; const Srv: TCliente; const Dir: string);
begin
  var D := Jaula + '\' + Dir + '\P';
  Srv.Call('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 120);
  Srv.Call('delphi_create', ['kind', 'unit', 'name', 'UEmo', 'project', D + '\P.dpr', 'content', UNIDAD.Replace(#13#10, #10)],
    120);
  var Dpr := D + '\P.dpr';
  Srv.Call('delphi_edit', ['path', Dpr, 'old', '    Writeln(''P running'');', 'new', '    Writeln(''P running'', Doble(21));'],
    120);
  // la linea se busca: el esqueleto de consola cambia (1.20.1, {$R *.res})
  var LasLineas := Lineas(TextoUtf8(Dpr));
  var Lin := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains('Doble(21)');
end);
  ASale1 := Dpr;
  ASale2 := Lin;
  ASale3 := LasLineas[Lin].IndexOf('Doble') + 2;
end;

{ Mete un E2003 en el .dpr y pide delphi_diagnostics; un lint lento contesta "en curso" y se vuelve a pedir (la misma llamada lo recoge). }
function TMotorSinCarpeta1182.DiagnosticsConError(const Srv: TCliente; const Dpr: string): string;
var
  R: string;
begin
  Srv.Call('delphi_edit', ['path', Dpr, 'old', '    Writeln(''P running'', Doble(21));', 'new',
    '    Writeln(NoExisteNada, ''P running'', Doble(21));'], 120);
  for var X := 0 to 5 do
  begin
    R := Srv.Call('delphi_diagnostics', ['path', Dpr], 240);
    if not R.Contains('"in-progress"') then
      Break;
  end;
  Result := R;
end;

procedure TMotorSinCarpeta1182.Mide;
begin
  Arranca([], 300);
  var Dpr: string;
  var Lin: Integer;
  var Col: Integer;
  Proyecto(Dpr, Lin, Col, Srv, 'Emo'#$D83D#$DE00);
  var R := Llama('delphi_definition', ['path', Dpr, 'line', Lin, 'character', Col], 240);
  Check('E1 definition bajo una carpeta con emoji: LSP-043 (el motor pierde la carpeta), no LSP-038',
    Es(R, SR_LSP_MOTOR_SIN_CARPETA_FMT) and not Es(R, SR_LSP_DEF_FUERA_FMT), Copy(R, 1, 300));
  R := Llama('delphi_references', ['path', Dpr, 'line', Lin, 'character', Col], 240);
  Check('E2 references del mismo: LSP-043', Es(R, SR_LSP_MOTOR_SIN_CARPETA_FMT), Copy(R, 1, 300));
  R := DiagnosticsConError(Srv, Dpr);
  Check('E4 diagnostics de un E2003 bajo la carpeta con emoji: LSP-045, no "0 errors"',
    Es(R, SR_LSP_LINT_MOTOR_PIERDE_FMT) and not R.Contains('"errors":0'), Copy(R, 1, 300));
  Proyecto(Dpr, Lin, Col, Srv, 'SinEmo');
  R := Llama('delphi_definition', ['path', Dpr, 'line', Lin, 'character', Col], 240);
  Check('E3 control: sin emoji la definicion sale (UEmo.pas, linea 9)', not Fallo(R) and R.Contains('UEmo.pas') and
    not R.Contains('LSP-04'), Copy(R, 1, 300));
  R := DiagnosticsConError(Srv, Dpr);
  Check('E5 control: el mismo E2003 sin emoji se lintea (errors=1, E2003)', R.Contains('"errors":1') and
    R.Contains('E2003') and not Es(R, SR_LSP_LINT_MOTOR_PIERDE_FMT), Copy(R, 1, 300));
end;

initialization
  Apunta('motor_sin_carpeta_1182', 'el motor pierde la carpeta 1182 (punto 5)', TMotorSinCarpeta1182);

end.
