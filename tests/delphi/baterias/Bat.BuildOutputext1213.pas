unit Bat.BuildOutputext1213;

{ El nombre del binario lo manda OutputExt (1.21.3). Un .dproj puede declarar
  <OutputExt> por plataforma y configuracion (Project Options > Application >
  Target file extension): el IDE y msbuild escriben entonces <proyecto>.<OutputExt>
  (App.x64.exe, App.Debug.exe). Hasta la 1.21.2 quien buscaba el
  binario (ResolveBuildOutput: el "output" de delphi_build y el exe de
  delphi_test) solo probaba <proyecto>.exe/.dll/.bpl, y el DeployFile del
  .deployproj se escribia con .exe a secas. Medido el 21-oct-2026 con un
  proyecto real: el build de Win32 contesto "output" con un <proyecto>.exe de
  diciembre de 2025 que quedaba en la carpeta, mientras acababa de escribir el
  .DPI.exe al lado; en Win64 no contesto ninguno. Ahora UN nombrador
  (Lsp.Dproj.NombreDelBinario) compone el nombre como los targets.

    E1  con <OutputExt>Mio.exe</OutputExt> en la config: "output" es
        Fixture.Mio.exe y el fichero existe
    E2  con un Fixture.exe VIEJO plantado en la carpeta de salida: "output"
        sigue siendo Fixture.Mio.exe (no el viejo)
    E3  sin OutputExt: "output" es Fixture.exe (como siempre)
    E4  el DeployFile que escribe add-deployfile en el .deployproj nombra
        Fixture.Mio.exe en Debug (donde OutputExt esta declarada) y Fixture.exe
        en Release (donde no), como lo escribe el IDE: por configuracion

  E1, E2 y E4 son ROJAS contra 1.21.2 (pasar su exe como argumento).

  De tests\python\test_build_outputext_1213.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBuildOutputext1213 = class(TPrueba)
  strict private
    function LeeUno(const Path: string): string;
    procedure Guarda(const Path: string; const ElTexto: string);
    procedure Fixture(out ASale1: string; out ASale2: string; const Nombre: string; const Outputext: string = '');
    function Build(const Dproj: string): string;
    function Salida(const R: string): string;
    function Detalle(const R: string): string;
  public
    procedure Mide; override;
  end;

function TBuildOutputext1213.LeeUno(const Path: string): string;
begin
  Exit(TextoUtf8(Path));
end;

procedure TBuildOutputext1213.Guarda(const Path: string; const ElTexto: string);
begin
  EscribeCrudo(Path, #$EF#$BB#$BF + AUtf8(ElTexto));
end;

procedure TBuildOutputext1213.Fixture(out ASale1: string; out ASale2: string; const Nombre: string; const Outputext: string = '');
begin
  var Dir := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check(Nombre + ': fixture creada', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Dproj := Dir + '\Fixture.dproj';
  if Outputext <> '' then
  begin
    var Xml := LeeUno(Dproj);
    // en el grupo de la config Debug (su clave, la del .dproj), para todas las plataformas
    var Cond := '''$(' + ClaveDeConfig(Xml, 'Debug') + ')''!=''''';
    var Grupo := '    <PropertyGroup Condition="' + Cond + '">'#13#10'        <OutputExt>' + Outputext +
      '</OutputExt>'#13#10'    </PropertyGroup>'#13#10'    <ItemGroup>';
    Check(Nombre + ': fixture con OutputExt', Xml.Contains('    <ItemGroup>'), Copy(Xml, 1, 300));
    Guarda(Dproj, StringReplace(Xml, '    <ItemGroup>', Grupo, []));
  end;
  ASale1 := Dir;
  ASale2 := Dproj;
end;

function TBuildOutputext1213.Build(const Dproj: string): string;
begin
  Result := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 600);
end;

function TBuildOutputext1213.Salida(const R: string): string;
begin
  Result := (TJson.De(R)['output'].Txt).Replace('/', '\');
end;

function TBuildOutputext1213.Detalle(const R: string): string;
begin
  var J := TJson.De(R);
  Result := Copy(BoolToStr(J['errors'].Algo or J['error'].Algo or (Copy(R, 1, 300) <> ''), True), 1, 400);
end;

procedure TBuildOutputext1213.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  // E1: OutputExt manda el nombre
  var Dir: string;
  var Dproj: string;
  Fixture(Dir, Dproj, 'e1', 'Mio.exe');
  var R := Build(Dproj);
  Check('E1 con OutputExt compila', TJson.De(R)['success'].Si, Detalle(R));
  Check('E1 "output" es Fixture.Mio.exe y existe', Salida(R).ToLower.EndsWith('\win64\debug\fixture.mio.exe') and
    TFile.Exists(Dir + '\Win64\Debug\Fixture.Mio.exe'), UnoUOtro(Salida(R), Copy(R, 1, 300)));
  // E2: un .exe viejo al lado no es el de este build
  var Viejo := Dir + '\Win64\Debug\Fixture.exe';
  EscribeCrudo(Viejo, 'MZ viejo');
  var Antiguo := Segundos - (300 * 86400);
  TFile.SetLastWriteTime(Viejo, Antiguo);
  R := Build(Dproj);
  Check('E2 con un Fixture.exe viejo plantado, "output" sigue siendo Fixture.Mio.exe',
    Salida(R).ToLower.EndsWith('\fixture.mio.exe'), UnoUOtro(Salida(R), Copy(R, 1, 300)));
  // E3: sin OutputExt, como siempre
  var Carpeta3: string;
  var Dproj3: string;
  Fixture(Carpeta3, Dproj3, 'e3');
  R := Build(Dproj3);
  Check('E3 sin OutputExt "output" es Fixture.exe', Salida(R).ToLower.EndsWith('\win64\debug\fixture.exe'),
    UnoUOtro(Salida(R), Copy(R, 1, 300)));
  // E4: el DeployFile del .deployproj
  var Dato := Dir + '\datos.txt';
  Escribe(Dato, Crlf('datos'#10));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Dato]);
  Check('E4 add-deployfile crea el manifiesto', not Fallo(R), Copy(R, 1, 300));
  var Manifiesto := Dir + '\Fixture.deployproj';
  var ElTexto: string;
  if TFile.Exists(Manifiesto) then
    ElTexto := LeeUno(Manifiesto)
  else
    ElTexto := '';
  Check('E4 el DeployFile del proyecto nombra Fixture.Mio.exe en Debug y Fixture.exe en Release (por config)',
    ElTexto.Contains('Win64\Debug\Fixture.Mio.exe') and ElTexto.Contains('Win64\Release\Fixture.exe'), Copy(ElTexto, 1, 600));
end;

initialization
  Apunta('build_outputext_1213', 'build outputext 1213', TBuildOutputext1213);

end.
