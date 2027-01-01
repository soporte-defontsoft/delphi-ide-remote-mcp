unit Bat.BuildSymlink1230;

{ Un symlink de FICHERO en el arbol del proyecto que apunta FUERA de las
  raices: la puerta del build no lo negaba (V3 de la 1.23). El camino del `in` del
  .dpr ya lo cierra V14 (LecturasDelIn -> ReadPathDenied, en la base). Lo que
  quedaba: IncludeDirectivesDenied recorre la carpeta del proyecto (WalkFiles) y
  solo miraba enlaces DUROS (EnlaceDuroIlegible) y las directivas, no si un fichero
  del arbol es un SYMLINK cuyo destino real esta fuera; dcc, que lo resuelve,
  leeria el contenido de fuera. Es el analogo de W12 (enlace duro) de
  test_build_lista_blanca con un symlink.

  Necesita modo desarrollador (crear un symlink de fichero); si no esta, NOTA.

    V1 (V3) un .pas del arbol es un symlink a un fichero de FUERA: la puerta lo
       niega   [ROJO contra el build sin el arreglo: hoy compila]
    V2 (guarda) un symlink a un fichero de DENTRO: compila (su destino real esta
       en la jaula)

  De tests\python\test_build_symlink_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  MARCA = 'SECRETO-DE-FUERA-V3-MARCA';
  DENTRO = 'unit Dentro;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  DPR = 'program Fixture;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  System.SysUtils,'#13#10'  ' +
      'Fuera;'#13#10'begin'#13#10'  Writeln(SECRETO_V3);'#13#10'end.'#13#10;

type
  TBuildSymlink1230 = class(TPrueba)
  strict private
    function MarcaEn(const Exe_: string): Boolean;
    function PuedeSymlink(const Link: string; const Target: string): Boolean;
    procedure Fixture(out ASale1: string; out ASale2: string; const Nombre: string);
    function Build(const Proyecto: string): string;
    function Compila(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TBuildSymlink1230.MarcaEn(const Exe_: string): Boolean;
var
  Data: string;
begin
  // la marca como Delphi la deja en el exe de un Writeln: UTF-16LE (string) o ascii
  if (Exe_ = '') or not Existe(Exe_) then
    Exit(False);
  Data := Crudo(Exe_);
  Result := Data.Contains(AUtf16(MARCA)) or Data.Contains(MARCA);
end;

function TBuildSymlink1230.PuedeSymlink(const Link: string; const Target: string): Boolean;
begin
  try
    Exige(Symlink(Link, Target), 'el enlace simbolico');
    Exit(EsEnlace(Link));
  except
    Exit(False);
  end;
end;

procedure TBuildSymlink1230.Fixture(out ASale1: string; out ASale2: string; const Nombre: string);
begin
  var Dir := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  // sin el proyecto no habria carpeta donde poner el enlace, y se tomaba por "aqui no se pueden crear": un servidor roto salia sin medir, no rojo
  Exige(Existe(Dir + '\Fixture.dproj'), 'el proyecto de prueba: ' + Copy(R, 1, 200));
  ASale1 := Dir;
  ASale2 := Dir + '\Fixture.dproj';
end;

function TBuildSymlink1230.Build(const Proyecto: string): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
end;

function TBuildSymlink1230.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

procedure TBuildSymlink1230.Mide;
begin
  // hermana de BASE: fuera de la raiz
  var Fuera := OtraCarpeta('build-symlink-1230-fuera');
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var Unit_ := 'unit Fuera;'#13#10'interface'#13#10'const SECRETO_V3 = ''' + MARCA +
    ''';'#13#10'implementation'#13#10'end.'#13#10;
  // el .dpr USA Fuera y lo imprime: si dcc llega a compilar (sin el arreglo), la marca queda en el exe -> prueba MEDIDA de que
  // dcc leyo el fichero de FUERA, no solo de que la puerta no nego (el .pas suelto en la carpeta no bastaba) uses Fuera SIN
  // "in 'Fuera.pas'": asi no lo juzga V14 (LecturasDelIn, el `in` del .dpr -> BUILD-061); dcc encuentra Fuera.pas en la
  // carpeta del proyecto (el symlink) y es LA barrera de V3 (el recorrido de la carpeta -> BUILD-063) la que tiene que
  // negarlo. Sin V3, dcc compila el symlink y lee fuera.
  Escribe(Fuera + '\Fuera.pas', Unit_);
  // sin modo desarrollador: el salto, por fin(sin_checks=) y no por un rojo de "0 checks" (revisor de baterias de la 1.27)
  var SIN: string := '';
  var Dir: string;
  var Proyecto: string;
  Fixture(Dir, Proyecto, 'fuera');
  var Link := Dir + '\Fuera.pas';
  if not PuedeSymlink(Link, Fuera + '\Fuera.pas') then
    SIN := 'no se puede crear un symlink de fichero (modo desarrollador apagado): V3 no se mide'
  else
  begin
    // el .dpr USA Fuera (el symlink) y lo imprime: con el arreglo la puerta niega antes de compilar; SIN el arreglo dcc lo
    // sigue, compila y la marca aparece en el exe -> leer fuera es REAL, no solo "no nego"
    Escribe(Dir + '\Fixture.dpr', DPR);
    var R := Build(Proyecto);
    // la ruta REAL del exe (no el campo output, que viene en notacion del servidor srvc:\...): salida por defecto de un
    // console Win64 Debug
    var ExeFx := Dir + '\Win64\Debug\Fixture.exe';
    Check('V1 (V3) un .pas del arbol symlink a FUERA: la puerta lo niega (BUILD-063) y dcc no lee fuera',
      Abre(R, SR_BUILD_FUENTE_ENLACE_FUERA_FMT) and not Compila(R) and not MarcaEn(ExeFx), Copy(R, 1, 400));
    var C2: string;
    var P2: string;
    Fixture(C2, P2, 'dentro');
    var LaReal := C2 + '\objetivo';
    CreaCarpeta(LaReal);
    Escribe(LaReal + '\Dentro.pas', Crlf(DENTRO));
    Exige(Symlink(C2 + '\Dentro.pas', LaReal + '\Dentro.pas'), 'el enlace simbolico');
    R := Build(P2);
    Check('V2 (guarda) un symlink a un fichero de DENTRO compila (su destino real esta en la jaula)', Compila(R),
      Copy(R, 1, 400));
  end;
  if SIN <> '' then
    NoMide(SIN);
end;

initialization
  Apunta('build_symlink_1230', 'un symlink de fichero del arbol que sale de las raices lo niega la puerta, V3 de la 1.23',
    TBuildSymlink1230);

end.
