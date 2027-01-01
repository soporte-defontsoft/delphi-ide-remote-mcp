unit Bat.EngineDunitx;

{ The engine's own DUnitX suite (src/LspUnitTests), run THROUGH the server.

  The Python batteries are black-box: a non-Delphi client talks to the exe as
  shipped. This is the step below: unit tests of the engine's units (the
  encoding detector and its inverses, the designer binary shape and the RTL
  round trip, the .dproj hazard scan) written in DUnitX, born through
  `delphi_create kind=project-test` (24-sep-2026) and executed here by
  `delphi_test run`, so the suite is part of the regression and the tool that
  runs tests is measured on a real suite every release. Since 1.11.0 that run
  is the LOGIC part of the suite (delphi_test's container sees nothing but the
  test's own folder), and the whole suite is run directly by the battery.

  De tests\python\test_engine_dunitx.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEngineDunitx = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

const
  // Desde la 1.11.0 delphi_test corre un test en un contenedor de Windows suyo, sobre una copia de su carpeta de salida: no ve nada mas
  // (Lsp.Sandbox). Parte de esta suite no es logica pura y no puede correr ahi (medido el 2-oct-2026: LspTests.Foto y LspTests.Motor montan
  // sus fixtures junto al exe y le preguntan a la jaula por ellos, y Motor arranca el DelphiLSP de verdad). Por eso se mide dos veces: la
  // LOGICA por delphi_test, y la suite ENTERA lanzada directamente por esta bateria. Lo que NO esta aqui corre solo en la entera: Foto y
  // Motor; GitArgs, sin medir dentro del contenedor; Vigia, que escribe una clave suya en HKCU; los de LspTests.ReclamaArbol (reclamar la
  // DACL de una carpeta nacida cerrada es una escritura de seguridad que el contenedor no puede hacer, medido el 26-oct-2026); y
  // LspTests.RestauraEnlaceDuro, que crea una ruta larga que no cabe bajo la carpeta del contenedor.
  PURAS = 'LspTests.Pascal,LspTests.Encodings,LspTests.Dproj,LspTests.DesignerBin,LspTests.Mensajes,LspTests.Rutas,LspTests.Images,' +
    'LspTests.Docs,LspTests.Log,LspTests.LetrasDeRed,LspTests.DesignerMetaGen,LspTests.RutasOrdinal,LspTests.JuezCompilador';
  // con suelo: un filtro que dejase de casar con casi todo seguiria "verde" con 1
  MIN_LOGICA = 451; // medido el 25-dic-2026: 451 de 649 corren en el contenedor
  MIN_TESTS = 649;

function TEngineDunitx.SitioDelExe: string;
begin
  Result := '';
end;

{ 'Tests Found : 649' de la salida de la suite; -1 si no lo dice. }
function Cuenta(const ASalida, ANombre: string): Integer;
begin
  var M := TRegEx.Match(ASalida, 'Tests ' + ANombre + '\s*:\s*(\d+)');
  Result := if M.Success then M.Groups[1].Value.ToInteger else -1;
end;

procedure TEngineDunitx.Mide;
begin
  // el repo de verdad no se toca: la suite se compila y se corre en una copia de sus fuentes
  var Suyo := Base + '\repo';
  CopiaDelRepo(Suyo, ['src', 'vendor']);
  var Suite := Suyo + '\src\UnitTests\LspUnitTests.dproj';
  // La jaula es el repo entero, como el workspace de verdad: la suite vive en src\ y las unidades que enlaza traen ficheros de carpetas
  // hermanas (el .inc de la clave del nodo), que una jaula de solo src niega. AllowTests, como lo declararia un workspace
  Arranca(['DELPHI_MCP_ROOTS=' + Suyo, 'DELPHI_MCP_ALLOW_TESTS=1'], 900, '', '', 'eng');
  Check('la suite existe en src/', TFile.Exists(Suite), Suite);
  var R := Llama('delphi_test', ['command', 'discover', 'path', Suite]);
  var Suyas := LosQue(DeCadaGrupo(TJson.De(R), 'projects'), function(const X: TJson): Boolean
    begin
      Result := X['path'].Txt.Contains('LspUnitTests');
    end);
  Check('discover la reconoce como DUnitX', (Suyas <> nil) and Todos(Suyas, function(const X: TJson): Boolean
    begin
      Result := X['framework'].Txt = 'DUnitX';
    end), Copy(R, 1, 300));
  // el plazo del EJECUTABLE, dicho: sin el son los 120 s por defecto del servidor, y la suite crece
  R := Llama('delphi_test', ['command', 'run', 'project', Suite, 'platform', 'Win64', 'filter', PURAS, 'timeoutms', 300000], 900);
  var J := TJson.De(R);
  var Corrio := MatchStr(J['result'].Txt, ['pass', 'fail']);
  Check('run: compila y corre', Corrio, Copy(R, 1, 1200));
  Check('run: la parte de logica pasa en su contenedor (0 fallos, sandboxed)', (J['result'].Txt = 'pass') and (J['failed'].Num = 0) and
    J['sandboxed'].Si, Copy(J['failures'].Txt + R, 1, 1500));
  Check('run: veredicto por numeros, no por exit code', J['verdictFrom'].Txt = 'counts', Copy(R, 1, 200));
  Check('run: exitCode 0', J['exitCode'].Num = 0, Copy(R, 1, 200));
  // Si ni siquiera se lanzo dentro de la jaula, el error ya esta contado: no lanzar luego el binario directamente (TEST-026/0xC0000142,
  // 3-oct-2026)
  if not Corrio then
    Exit;
  var EnContenedor := J['total'].Num(0);
  // un filter que DUnitX no casa - un comodin: su TNameFilter casa el principio del nombre de un fixture o el nombre entero de un test -
  // corre cero tests y sale con 0; la respuesta dice lo que casa (TEST-035). El binario ya esta compilado: nobuild
  var J2 := TJson.De(Llama('delphi_test', ['command', 'run', 'project', Suite, 'platform', 'Win64', 'nobuild', True, 'filter', '*Pascal*',
    'timeoutms', 300000], 600));
  Check('run: un filter con comodin no corre nada, y filterNote dice lo que casa (TEST-035)', (J2['result'].Txt = 'no-tests') and
    Es(J2['filterNote'].Txt, SN_TEST_FILTRO_SIN_TESTS_FMT) and J2['filterNote'].Txt.Contains('*Pascal*'), Copy(J2.Txt, 1, 500));
  // la suite ENTERA, lanzada directamente: el ejecutable que acaba de compilar delphi_test - el que dice su "binary", no una ruta escrita
  // aqui: con otra configuracion o salida se corria uno viejo -, con las raices que sus pruebas de la jaula usan
  var DeSuite := J['binary'].Txt;
  if DeSuite <> '' then
    DeSuite := RutaReal(DeSuite);
  Check('run: dice que binario compilo y corrio, y existe', TFile.Exists(DeSuite), DeSuite);
  // ...desde una COPIA en una carpeta HERMANA de su salida (C6 de la 1.29): desde la salida del repo Windows niega a la suite el enlace
  // simbolico, el perfil del contenedor y HKCU, y 21 tests salian "no se mide" contando como pasados. Hermana y no en otro sitio: las
  // fuentes de prueba se buscan desde el exe y lo que crea junto a el tiene que caer en la jaula
  var Copia := ExtractFileDir(ExtractFileDir(DeSuite)) + '\CopiaDeLaBateria';
  CreaCarpeta(Copia);
  TFile.Copy(DeSuite, Copia + '\' + ExtractFileName(DeSuite));
  var S := Ejecuta([Copia + '\' + ExtractFileName(DeSuite)], Copia, ['DELPHI_MCP_ROOTS=' + Suyo], 300);
  // (en Python, que la corre en el repo, aqui se mira que su copia no se quede)
  // lo que la suite NO midio (LspTests.Comun.NoSeMide): para DUnitX cuenta como pasado; aqui se dice y es un FALLO: en esta maquina se mide
  // todo (7-nov-2026)
  var NoMedidos := LosQue(Lineas(S.Texto), function(const L: string): Boolean
    begin
      Result := L.StartsWith('NOTA no se mide');
    end);
  for var L in NoMedidos do
    Writeln('NOTA suite entera: ' + L);
  Check('suite entera desde la copia hermana: lo que pide un privilegio (enlace, contenedor, HKCU) se MIDE, ninguna NOTA no se mide (C6)',
    NoMedidos = nil, Junta(Copy(NoMedidos, 0, 5)));
  var Total := Cuenta(S.Texto, 'Found');
  var Pasados := Cuenta(S.Texto, 'Passed');
  Check('suite entera: corre y cuenta', Total > 0, Cola(S.Texto, 600));
  Check('suite entera: 0 fallos', (Cuenta(S.Texto, 'Failed') = 0) and (Cuenta(S.Texto, 'Errored') = 0), Cola(S.Texto, 1500));
  Check(Format('el filtro de delphi_test corrio la parte de logica: %d de %d, al menos %d', [EnContenedor, Total, MIN_LOGICA]),
    (0 < EnContenedor) and (EnContenedor < Total) and (EnContenedor >= MIN_LOGICA), Format('contenedor=%d entera=%d', [EnContenedor, Total]));
  // el total en la linea del check: subir MIN_TESTS sin adivinarlo
  Check(Format('suite entera: al menos %d tests, todos pasados (hay %d)', [MIN_TESTS, Total]), (Total >= MIN_TESTS) and (Pasados = Total),
    Format('%d de %d', [Pasados, Total]));
  Check('suite entera: exitCode 0', S.Codigo = 0, Cola(S.Texto, 300));
end;

initialization
  Apunta('engine_dunitx', 'engine-dunitx battery', TEngineDunitx, True); // compila las unitarias

end.
