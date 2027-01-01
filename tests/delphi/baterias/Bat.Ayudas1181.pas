unit Bat.Ayudas1181;

{ Lo que confundio a Hermes en la validacion de la 1.18.0, contestado desde
  el servidor (1.18.1, 10-oct-2026). Solo textos: lo que cada negativa le dice
  al agente que haga despues.

    A1  delphi_report read con un nombre que no tiene la forma de un informe
        ('..', una ruta, un nombre suelto, dos carpetas): REPORT-012 lo dice,
        sin buscar nada (antes REPORT-008, "no esta").
    A2  control: un nombre CON la forma que no esta sigue siendo REPORT-008.
    A3  delphi_git init sobre una carpeta que no existe: GIT-026 con la pista
        GIT-064 (init no la crea; como crearla), y no se crea.
    A4  control: otro comando en esa carpeta es GIT-026 sin la pista de init.
    A5  removeuses sin section con el uses solo en interface: USES-016 y la
        pista USES-024 con section=interface; con ella, se quita.
    A6  el mismo caso con clausula: USES-017 (ninguna esta) y USES-018 (una de
        dos), y la pista nombra solo la que esta en la otra seccion; tambien
        al reves (section=interface con la unit en implementation).
    A7  control: una unit que no esta en ninguna seccion, USES-017 sin pista.
    A8  delphi_test con un comando que no existe: TEST-014 repite lo recibido y
        dice lo que toma cada comando; sin nada, TEST-015 dice que una llamada
        sin command es un discover y como se corre.

  De tests\python\test_ayudas_1181.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TAyudas1181 = class(TPrueba)
  strict private
    function Unidad(const Nombre: string; const DeInterface: TArray<string>; const DeImplementation: TArray<string>): string;
  public
    procedure Mide; override;
  end;

{ Una unit con las uses que se le den (vacia = sin clausula). }
function TAyudas1181.Unidad(const Nombre: string; const DeInterface: TArray<string>; const DeImplementation: TArray<string>): string;
begin
  var Ruta := Jaula + '\' + Nombre + '.pas';
  var LasLineas: TArray<string> := [Format('unit %s;', [Nombre]), '', 'interface', ''];
  if DeInterface <> nil then
    LasLineas := LasLineas + ['uses', Format('  %s;', [string.Join(', ', DeInterface)]), ''];
  LasLineas := LasLineas + ['implementation', ''];
  if DeImplementation <> nil then
    LasLineas := LasLineas + ['uses', Format('  %s;', [string.Join(', ', DeImplementation)]), ''];
  LasLineas := LasLineas + ['end.', ''];
  Escribe(Ruta, Crlf(string.Join(#10, LasLineas)));
  Result := Ruta;
end;

procedure TAyudas1181.Mide;
begin
  Arranca([], 300);
  // A1-A2: delphi_report read
  var Malos: TArray<string> := ['..\..\etc\passwd', 'settings.ini', 'hermes\sub\20261010-000000-bug-x.md', Jaula +
    '\20261010-000000-bug-x.md'];
  var Rs := Cada(Malos, function(N: string): string
begin
  Result := Llama('delphi_report', ['command', 'read', 'name', N]);
end);
  Check(Format('A1 read con un nombre que no tiene la forma de un informe: REPORT-012 lo dice, en los %d', [Length(Malos)]),
    Todos(Rs, function(const R: string): Boolean
begin
  Result := Abre(R, SR_REPORT_NOMBRE_FMT) and Rechazado(R);
end), string.Join(' | ', Cada(Rs, function(R: string): string
begin
  Result := Copy(R, 1, 160);
end)));
  var R := Llama('delphi_report', ['command', 'read', 'name', 'hermes\20261010-000000-bug-no-esta.md']);
  Check('A2 control: un nombre CON la forma que no esta sigue siendo REPORT-008', Abre(R, SR_REPORT_NO_ESTA_FMT),
    Copy(R, 1, 200));
  // A3-A4: delphi_git init
  var Falta := Jaula + '\nuevo-repo';
  R := Llama('delphi_git', ['command', 'init', 'repo', Falta]);
  Check('A3 init en una carpeta que no existe: GIT-026 con la pista GIT-064, y no se crea',
    Abre(R, SR_GIT_DIR_NOT_FOUND_FMT) and Es(R, SN_GIT_INIT_NO_CREA) and not Existe(Falta), Copy(R, 1, 300));
  R := Llama('delphi_git', ['command', 'status', 'repo', Falta]);
  Check('A4 control: status en esa carpeta es GIT-026 sin la pista de init', Abre(R, SR_GIT_DIR_NOT_FOUND_FMT) and
    not Es(R, SN_GIT_INIT_NO_CREA), Copy(R, 1, 300));
  // A5-A7: removeuses
  var U1 := Unidad('USoloIntf', ['System.SysUtils', 'System.Classes'], nil);
  R := Llama('delphi_edit', ['path', U1, 'removeuses', 'System.Classes']);
  Check('A5 removeuses sin section, uses solo en interface: USES-016 y la pista USES-024 con section=interface',
    Abre(R, SN_REMOVEUSES_NO_CLAUSE_FMT) and Es(R, SN_REMOVEUSES_EN_LA_OTRA_FMT) and
    R.Contains('System.Classes is in the interface uses: pass section=interface'), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', U1, 'removeuses', 'System.Classes', 'section', 'interface']);
  Check('A5 ...y con section=interface se quita', Abre(R, SN_REMOVEUSES_REMOVED_FMT) and not TextoUtf8(U1).Contains('Classes'),
    Copy(R, 1, 300));
  var U2 := Unidad('UDos', ['System.SysUtils', 'System.Classes'], ['System.Math', 'System.IOUtils']);
  R := Llama('delphi_edit', ['path', U2, 'removeuses', 'System.Classes']);
  Check('A6 con clausula en implementation y la unit en interface: USES-017 y la pista', Abre(R, SN_REMOVEUSES_ABSENT_FMT) and
    Es(R, SN_REMOVEUSES_EN_LA_OTRA_FMT) and R.Contains('pass section=interface'), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', U2, 'removeuses', 'System.Math;System.SysUtils']);
  Check('A6 ...una de dos: quita System.Math y la pista nombra solo System.SysUtils (USES-018)',
    Abre(R, SN_REMOVEUSES_REMOVED_FMT) and Es(R, SN_REMOVEUSES_SOME_ABSENT_FMT) and
    R.Contains('System.SysUtils is in the interface uses') and not R.Contains('System.Math is in') and
    not TextoUtf8(U2).Contains('System.Math'), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', U2, 'removeuses', 'System.IOUtils', 'section', 'interface']);
  Check('A6 ...y al reves: section=interface con la unit en implementation, la pista dice section=implementation',
    Abre(R, SN_REMOVEUSES_ABSENT_FMT) and R.Contains('System.IOUtils is in the implementation uses: pass ' +
        'section=implementation'), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', U2, 'removeuses', 'Vcl.Forms']);
  Check('A7 control: una unit que no esta en ninguna seccion, USES-017 sin pista', Abre(R, SN_REMOVEUSES_ABSENT_FMT) and
    not Es(R, SN_REMOVEUSES_EN_LA_OTRA_FMT), Copy(R, 1, 300));
  // A8: delphi_test
  R := Llama('delphi_test', ['command', 'list']);
  Check('A8 delphi_test con un comando que no existe: TEST-014 repite "list" y dice lo que toma cada uno',
    Abre(R, SR_TEST_CMD_FMT) and R.Contains('"list"') and R.Contains('with path') and R.Contains('with project'),
    Copy(R, 1, 300));
  R := Llama('delphi_test', []);
  Check('A8 ...y sin nada: TEST-015 dice que una llamada sin command es un discover, y como se corre',
    Abre(R, SR_TEST_NEED_PATH) and R.Contains('no command is a discover') and R.Contains('command=run'), Copy(R, 1, 300));
  // sys.exit: la carpeta se borra en el finally
end;

initialization
  Apunta('ayudas_1181', 'ayudas 1181 battery', TAyudas1181);

end.
