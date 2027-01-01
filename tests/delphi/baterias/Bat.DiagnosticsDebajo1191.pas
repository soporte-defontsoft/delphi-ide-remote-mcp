unit Bat.DiagnosticsDebajo1191;

{ H7 de la 1.19.1 (informe de Hermes 091311, MEDIDO EN CRUDO el 15-oct con
  sonda_diag_subcarpeta.py contra el DelphiLSP.exe de bin\, sin este servidor):
  el motor NO publica warnings ni hints de una unidad que cuelga por DEBAJO de la
  carpeta de su proyecto (Sub1\, Domain\Models\), este listada en el o no; los
  errores si. En la carpeta del proyecto y en una carpeta HERMANA (..\Shared)
  publica todo. Descartados con el motor solo: projectFiles con la forma del IDE,
  la subcarpeta en -U, abrir antes el .dpr, el `in` absoluto, la forma de la uri.
  delphi_diagnostics decia "0 warnings, 0 hints" - un limpio falso, y sin decir
  con que proyecto se habia linteado (el de Hermes: el .dproj de la raiz de su
  sandbox, que no lista su unidad). Desde la 1.19.1 la respuesta nombraba el
  proyecto ("project") y lo decia (LSP-046).

  V61 de la 1.25, medido con el motor a pelo el 31-oct-2026: lo que decide es que la
  carpeta del "project" de los ajustes sea la de la unidad, y ese fichero no tiene
  que existir. Asi que ahora publica todo, y LSP-046 se fue.

    S1 una unidad del proyecto en Domain\Models con un W1036 y un H2077: los dos,
       y "project" = el .dproj de verdad
    S2 una unidad que no lista nadie, debajo de un .dproj de mas arriba (el
       caso de Hermes): los dos, y "project" = ese .dproj
    S3 una unidad de debajo que usa otra que solo encuentra el .dpr (in '...'), en
       otra carpeta: sin errores falsos, y su hint
    S4 un error de verdad en una unidad de debajo: se sigue diciendo
    S5 nada de nuestro en la carpeta de la unidad, ni en la respuesta
    S6 la carpeta se puede borrar despues del lint (el motor no se queda con ella)
    C1 control: la misma unidad en la carpeta del proyecto: W1036 y H2077, y "project"
    C2 control: en una carpeta HERMANA, del proyecto: W1036 y H2077

  De tests\python\test_diagnostics_debajo_1191.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba;

type
  TDiagnosticsDebajo1191 = class(TPrueba)
  strict private
    function Unidad(const Nombre: string): string;
    function Diagnostics(const Srv: TCliente; const Pas: string): string;
    function Todo(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TDiagnosticsDebajo1191.Unidad(const Nombre: string): string;
begin
  // un W1036 (Sobra sin valor) y un H2077 (Result2 que nadie lee)
  Result := Format('unit %s;'#10#10'interface'#10#10'function Prueba: Integer;'#10#10'implementation'#10#10'function ' +
      'Prueba: Integer;'#10'var'#10'  Result2: Integer;'#10'  Sobra: Integer;'#10'begin'#10'  Result2 := 7;'#10'  ' +
      'Result := Sobra;'#10'end;'#10#10'end.'#10, [Nombre]);
end;

{ Un lint lento contesta "en curso": la misma llamada lo recoge. }
function TDiagnosticsDebajo1191.Diagnostics(const Srv: TCliente; const Pas: string): string;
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

function TDiagnosticsDebajo1191.Todo(const R: string): Boolean;
begin
  Result := R.Contains('W1036') and R.Contains('H2077');
end;

procedure TDiagnosticsDebajo1191.Mide;
var
  DEAbajo: string;
  DEDPR: string;
begin
  Arranca([], 300);
  var D := Jaula + '\P';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 120);
  var Dpr := D + '\P.dpr';
  var Filas1: TArray<TArray<string>> := [
    ['UAbajo', 'Domain\Models'],
    ['UJunto', ''],
    ['UOtra', 'Otra\Parte']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var Sub := Fila[1];
    var A := Obj(['kind', 'unit', 'name', Nombre, 'project', Dpr, 'content', Unidad(Nombre)]);
    if Sub <> '' then
      Anade(A, ['dir', Sub]);
    Llama('delphi_create', A, 120);
  end;
  var Hermana := Jaula + '\Shared';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UHermana', 'dir', Hermana, 'content', Unidad('UHermana')], 120);
  Llama('delphi_config', ['command', 'add-unit', 'project', Dpr, 'path', Hermana + '\UHermana.pas'], 120);
  var Modelos := D + '\Domain\Models';
  var R := Diagnostics(Srv, Modelos + '\UAbajo.pas');
  Check('S1 unidad del proyecto en Domain\Models: W1036 y H2077, y el proyecto de verdad', Todo(R) and
    R.Contains('"project"') and R.Contains('P.dproj'), Copy(R, 1, 400));
  Check('S5 nada de nuestro en la respuesta: ni el nombre del proyecto de lint', not R.Contains(ProyectoDeLint),
    Copy(R, 1, 400));
  Check('S5 ...ni en la carpeta de la unidad, ni la unidad cambia', Iguales(Nombres(Modelos), ['UAbajo.pas']) and
    Copy(SinMarca(TalCual(Modelos + '\UAbajo.pas')), 1, 40).Contains('unit UAbajo'), Junta(Nombres(Modelos)));
  // una que solo encuentra el .dpr: escrita a mano, porque delphi_create registra su carpeta en el search path y entonces esto
  // pasaria sin que el servidor hiciera nada (medido con un mutante)
  CreaCarpeta(D + '\SoloIn');
  Escribe(D + '\SoloIn\USoloIn.pas', 'unit ' +
      'USoloIn;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  DEDPR := TalCual(Dpr);
  Escribe(Dpr, StringReplace(DEDPR, 'UAbajo in', 'USoloIn in ''SoloIn\USoloIn.pas'','#13#10'  UAbajo in', []));
  Check('S3 fixture: la unidad, en el .dpr', TextoUtf8(Dpr).Contains('USoloIn in') and
    not TextoUtf8(D + '\P.dproj').Contains('SoloIn'));
  DEAbajo := DeAnsi(Crudo(Modelos + '\UAbajo.pas'));
  Escribe(Modelos + '\UAbajo.pas', StringReplace(DEAbajo, 'implementation',
    'implementation'#13#10#13#10'uses'#13#10'  USoloIn, UJunto;', []), Ansi);
  Check('S3 fixture: el uses esta', TextoUtf8(Modelos + '\UAbajo.pas').Contains('USoloIn, UJunto'));
  R := Diagnostics(Srv, Modelos + '\UAbajo.pas');
  Check('S3 usa unidades que solo encuentra el .dpr: sin errores falsos, y sus avisos', Todo(R) and
    (TJson.De(R)['errors'].Num = 0) and not R.Contains('F2613'), Copy(R, 1, 500));
  Escribe(Modelos + '\UAbajo.pas', StringReplace(DEAbajo, 'Result := Sobra;', 'Result := Sobra + NoExiste;', []), Ansi);
  R := Diagnostics(Srv, Modelos + '\UAbajo.pas');
  Check('S4 un error de verdad en una unidad de debajo: se dice', R.Contains('E2003') and (TJson.De(R)['errors'].Num >= 1),
    Copy(R, 1, 500));
  // el motor de esa carpeta no se queda con ella
  var T := Llama('delphi_delete', ['path', Modelos], 120);
  Check('S6 la carpeta se puede borrar despues del lint', not Fallo(T) and not Existe(Modelos), Copy(T, 1, 300));
  R := Diagnostics(Srv, D + '\UJunto.pas');
  Check('C1 control: en la carpeta del proyecto, W1036 y H2077, y con "project"', Todo(R) and R.Contains('"project"') and
    R.Contains('P.dproj'), Copy(R, 1, 400));
  // antes de S2: con Raiz.dproj en la raiz, la hermana subiria hasta el
  R := Diagnostics(Srv, Hermana + '\UHermana.pas');
  Check('C2 control: en una carpeta HERMANA del proyecto, W1036 y H2077', Todo(R), Copy(R, 1, 400));
  // el caso de Hermes: una raiz con su .dproj y, mucho mas abajo, una unidad que no lista nadie; FindDproj sube hasta el de la
  // raiz
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Raiz', 'dir', Jaula], 120);
  var Suelta := Jaula + '\otro\scratch';
  Llama('delphi_create', ['kind', 'unit', 'name', 'USuelta', 'dir', Suelta, 'content', Unidad('USuelta')], 120);
  R := Diagnostics(Srv, Suelta + '\USuelta.pas');
  Check('S2 unidad que no lista nadie, debajo de un .dproj de mas arriba: W1036 y H2077, y ese .dproj', Todo(R) and
    R.Contains('Raiz.dproj'), Copy(R, 1, 400));
end;

initialization
  Apunta('diagnostics_debajo_1191', 'diagnostics debajo de la carpeta del proyecto 1191 (H7)', TDiagnosticsDebajo1191);

end.
