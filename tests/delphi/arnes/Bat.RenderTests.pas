unit Bat.RenderTests;

{ RenderTests, las pruebas de los renderizadores de forms (src\Render\Pruebas), tantas vueltas como se pida: sin cobayas y con las de DUMMY. No va en
  una pasada: se corre tras tocar un renderizador y antes de cada version. Lo que hace tests\python\rendertests_manual.py. El 1-nov-2026 salio una
  roja en una de muchas vueltas y no quedo cual: aqui la salida de una roja se queda en release-out. }

interface

const
  OPCION_RENDERTESTS = '--rendertests'; // Baterias --rendertests [vueltas]

{ Cuantas vueltas rojas. }
function CorreRenderTests(AVueltas: Integer): Integer;

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba;

const
  CASA = '\src\Render\Pruebas';

function CorreRenderTests(AVueltas: Integer): Integer;
var
  Codigo: Cardinal;
begin
  var Donde := Repo + CASA + '\Win64\Debug';
  var Exe := Donde + '\RenderTests.exe';
  Exige(TFile.Exists(Exe), 'no esta ' + Exe);
  Result := 0;
  for var Cobayas in ['', Repo + CASA + '\DUMMY'] do
  begin
    var Nombre := (if Cobayas = '' then 'sin_cobayas' else 'dummy');
    var Rojas := 0;
    var Cuantas: string := '?';
    for var V := 1 to AVueltas do
    begin
      // vacia, la de quien la lanza no cuenta
      var Sale := Corre(Format('"%s" --exitbehavior:Continue', [Exe]), Donde, ['RENDER_COBAYAS=' + Cobayas], Codigo);
      Cuantas := UnoUOtro(PrimerGrupo(Sale, 'Tests Found\s*:\s*(\d+)'), '?');
      var Malas := Todas(Sale, 'Tests (?:Failed|Errored)\s*:\s*(\d+)');
      if (Codigo = 0) and Iguales(Malas, ['0', '0']) then
        Continue;
      Inc(Rojas);
      CreaCarpeta(Repo + '\release-out');
      var Fichero := Format('%s\release-out\rendertests_rojo_%s_%d.txt', [Repo, Nombre, V]);
      TFile.WriteAllText(Fichero, Sale, TEncoding.UTF8);
      Writeln(Format('ROJA %s vuelta %d (codigo %d): %s', [Nombre, V, Codigo, Fichero]));
    end;
    Writeln(Format('== RenderTests %s: %s pruebas, %d vueltas, %d rojas ==', [Nombre, Cuantas, AVueltas, Rojas]));
    Inc(Result, Rojas);
  end;
end;

end.
