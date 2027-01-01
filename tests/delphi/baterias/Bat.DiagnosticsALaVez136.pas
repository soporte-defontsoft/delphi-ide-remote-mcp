unit Bat.DiagnosticsALaVez136;

{ F04 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: dos delphi_diagnostics del
  MISMO texto a la vez -> uno contestaba en 0,55 s y el otro "in-progress" a los 40 s (3 de 3), con una nota que dice
  que el lint sigue y no es asi. DelphiLSP publica UNA vez por cambio y la notificacion se la llevaba el primero; el
  segundo no enviaba nada (el mismo texto: un reintento) y esperaba su plazo entero. Ahora el que la recibe la deja
  para los que esperaban ese mismo lint (la misma version del documento).

  El servidor corre por HTTP: dos clientes a la vez, con una barrera.

    V1 dos diagnostics del mismo texto a la vez (dos vueltas, texto nuevo en cada una): los DOS con W1036 y H2077,
       ninguno "in-progress", los dos en menos de 20 s (ROJO contra la 1.35.0)
    V2 control: la llamada siguiente, sin cambiar el texto, contesta lo mismo

  De tests\python\test_diagnostics_a_la_vez_136.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

const
  TOKEN = 'test-token-diag-136';

type
  TDiagnosticsALaVez136 = class(TPrueba)
  strict private
    Port: Integer;
    Barrera_: IBarrera;
    Junto: string;
    Res: TArray<string>;
    Vale: TArray<Boolean>;
    Vuelta: Integer;
    function Unidad(const Nombre: string; const Marca: string): string;
    function Cliente_(const Nombre: string): TCliente;
    function Bien(const R: string): Boolean;
    procedure Uno(I: Integer);
  public
    procedure Mide; override;
  end;

function TDiagnosticsALaVez136.Unidad(const Nombre: string; const Marca: string): string;
begin
  // un W1036 (Sobra sin valor) y un H2077 (Result2 que nadie lee), como test_diagnostics_debajo_1191
  Result := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'function Prueba: ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Prueba: Integer;'#13#10'var'#13#10'  Result2: ' +
      'Integer;'#13#10'  Sobra: Integer;'#13#10'begin'#13#10'  Result2 := 7;'#13#10'  Result := ' +
      'Sobra;'#13#10'end;'#13#10#13#10'// %s'#13#10'end.'#13#10, [Nombre, Marca]);
end;

function TDiagnosticsALaVez136.Cliente_(const Nombre: string): TCliente;
begin
  var C: TCliente := Cliente(Port, TOKEN, 300);
  C := OtraSesion(C, Nombre);
  Result := C;
end;

function TDiagnosticsALaVez136.Bien(const R: string): Boolean;
begin
  Result := R.Contains('W1036') and R.Contains('H2077') and not R.Contains('"in-progress"');
end;

procedure TDiagnosticsALaVez136.Uno(I: Integer);
begin
  var Ci: TCliente := Cliente_(Format('diag136-%d-%d', [Vuelta, I]));
  Barrera_.Espera;
  var T0 := Segundos;
  var R := Ci.Call('delphi_diagnostics', ['path', Junto], 240);
  Res[I] := Format('%.1f s ', [Segundos - T0]) + R;
  Vale[I] := Bien(R) and (Segundos - T0 < 20);
end;

procedure TDiagnosticsALaVez136.Mide;
var
  H: IHilo;
  R: string;
begin
  var SRV_ := Base + '\srv';
  Port := PuertoLibre;
  EscribeDos(SRV_ + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10'Roots=%s'#10, [Port, TOKEN, Jaula]));
  ArrancaHttp(Port, nil, '', True);
  var C: TCliente := Cliente_('diag136');
  var D := Jaula + '\P';
  C.Call('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 120);
  Junto := D + '\UJunto.pas';
  C.Call('delphi_create', ['kind', 'unit', 'name', 'UJunto', 'project', D + '\P.dpr', 'content', Unidad('UJunto', 'inicio')],
    120);
  // el motor, en caliente: la primera vez arranca
  for var X := 0 to 5 do
  begin
    R := C.Call('delphi_diagnostics', ['path', Junto], 240);
    if not R.Contains('"in-progress"') then
      Break;
  end;
  var Vueltas: TArray<string> := nil;
  var Todas := True;
  for var V := 0 to 1 do
  begin
    Vuelta := V;
    // texto nuevo: el primero lanza un lint de verdad
    Escribe(Junto, Unidad('UJunto', Format('vuelta %d %f', [Vuelta, Segundos])), Ansi);
    Barrera_ := Barrera(2);
    Res := ['', ''];
    Vale := [False, False];
    var Hs := EnHilos(2, procedure(I: Integer)
begin
  Uno(I);
end);
    for H in Hs do
      H.Start;
    for H in Hs do
      H.Espera(300);
    Vueltas := Vueltas + Cada(Res, function(X: string): string
begin
  Result := Copy(X, 1, 160);
end);
    Todas := Todas and Vale[0] and Vale[1];
  end;
  Check('V1 dos diagnostics del mismo texto a la vez: los DOS con sus avisos y en menos de 20 s (ROJO contra la 1.35.0: ' +
      'el segundo, "in-progress" a los 40 s)', Todas, Junta(Vueltas));
  R := C.Call('delphi_diagnostics', ['path', Junto], 240);
  Check('V2 control: la llamada siguiente, sin cambiar el texto, contesta lo mismo', Bien(R), Copy(R, 1, 300));
end;

initialization
  Apunta('diagnostics_a_la_vez_136', 'dos diagnostics del mismo texto a la vez contestan los dos (F04 de la auditoria ' +
      'externa de la 1.35)', TDiagnosticsALaVez136);

end.
