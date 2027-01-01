unit Bat.MotoresTope136;

{ F03 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: con [Server] MaxEngines=1,
  delphi_diagnostics de una unidad de una SUBCARPETA del proyecto daba SIEMPRE LSP-033 ("el motor ya no esta"), en
  frio y en caliente. Esa unidad pide dos lints a la vez (el sintetico, que publica avisos y pistas, y el de los
  ajustes reales, que da los errores; E2250 caso A de la 1.30): al registrarse el segundo motor, el tope retiraba al
  primero - que entre su envio y su espera no tenia nada en vuelo - y la espera lo encontraba parado. LSP-033 manda
  repetir, y repetir fallaba igual. Ahora el lint reserva su motor (TLspClient.Reserva) hasta acabar.

    M1 MaxEngines=1, unidad de Domain\Models, en frio: W1036 y H2077, sin LSP-033 (ROJO contra la 1.35.0)
    M2 ...otra vez (en caliente): lo mismo
    M3 control: una unidad junto al proyecto (un solo lint): W1036 y H2077

  De tests\python\test_motores_tope_136.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TMotoresTope136 = class(TPrueba)
  strict private
    function Unidad(const Nombre: string): string;
    function Diagnostics(const Srv: TCliente; const Pas: string): string;
    function Bien(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TMotoresTope136.Unidad(const Nombre: string): string;
begin
  // un W1036 (Sobra sin valor) y un H2077 (Result2 que nadie lee), como test_diagnostics_debajo_1191
  Result := Format('unit %s;'#10#10'interface'#10#10'function Prueba: Integer;'#10#10'implementation'#10#10'function ' +
      'Prueba: Integer;'#10'var'#10'  Result2: Integer;'#10'  Sobra: Integer;'#10'begin'#10'  Result2 := 7;'#10'  ' +
      'Result := Sobra;'#10'end;'#10#10'end.'#10, [Nombre]);
end;

{ Un lint lento contesta "en curso": la misma llamada lo recoge. }
function TMotoresTope136.Diagnostics(const Srv: TCliente; const Pas: string): string;
var
  R: string;
begin
  for var X := 0 to 5 do
  begin
    R := Srv.Call('delphi_diagnostics', ['path', Pas], 240);
    if not R.Contains('"in-progress"') and not R.Contains('in progress') then
      Break;
  end;
  Result := R;
end;

function TMotoresTope136.Bien(const R: string): Boolean;
begin
  Result := R.Contains('W1036') and R.Contains('H2077') and not Es(R, SR_LSP_ENGINE_STOPPED);
end;

procedure TMotoresTope136.Mide;
begin
  Arranca(['DELPHI_MCP_MAX_ENGINES=1'], 300);
  var D := Jaula + '\P';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 120);
  var Dpr := D + '\P.dpr';
  var Filas1: TArray<TArray<string>> := [
    ['UAbajo', 'Domain\Models'],
    ['UJunto', '']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var Sub := Fila[1];
    var A := Obj(['kind', 'unit', 'name', Nombre, 'project', Dpr, 'content', Unidad(Nombre)]);
    if Sub <> '' then
      Anade(A, ['dir', Sub]);
    Llama('delphi_create', A, 120);
  end;
  var Abajo := D + '\Domain\Models\UAbajo.pas';
  var R := Diagnostics(Srv, Abajo);
  Check('M1 MaxEngines=1, unidad de una subcarpeta, en frio: sus avisos, sin LSP-033 (ROJO contra la 1.35.0)', Bien(R),
    Copy(R, 1, 400));
  R := Diagnostics(Srv, Abajo);
  Check('M2 ...y en caliente: lo mismo', Bien(R), Copy(R, 1, 400));
  R := Diagnostics(Srv, D + '\UJunto.pas');
  Check('M3 control: junto al proyecto (un solo lint), W1036 y H2077', Bien(R), Copy(R, 1, 400));
end;

initialization
  Apunta('motores_tope_136', 'el tope de motores no retira el motor que la misma llamada esta esperando (F03 de la ' +
      'auditoria externa de la 1.35)', TMotoresTope136);

end.
