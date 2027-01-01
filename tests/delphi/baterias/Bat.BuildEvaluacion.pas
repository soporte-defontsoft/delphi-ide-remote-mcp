unit Bat.BuildEvaluacion;

{ Contrato de evaluacion: solo ficheros propios del arnes, sin Exec.
  Una propiedad intenta leer un testigo externo; MSBuild intenta cargar otro
  proyecto que solo tiene Message. Ninguna fixture lanza programas ajenos.

  De tests\python\test_build_evaluacion.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBuildEvaluacion = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TBuildEvaluacion.Mide;
var
  Normal: string;
begin
  var Other := Base + '\testigos';
  CreaCarpeta(Other);
  Arranca([], 600);
  var Project := Jaula + '\Fixture';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Project]);
  Check('fixture creada', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Path := Project + '\Fixture.dproj';
  Normal := TextoUtf8(Path);
  var Marker := 'CONTRATO_EVALUACION_EXTERNO';
  var Witness := Other + '\testigo.txt';
  EscribeDos(Witness, Marker);
  var Nested := Other + '\fixture.proj';
  EscribeDos(Nested, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><Target ' +
      'Name="Fixture"><Message Text="' + Marker + '" Importance="High"/></Target></Project>');
  var Filas1: TArray<TArray<string>> := [
    ['propiedad-nbsp', '<PropertyGroup><Fixture>$(' + #160 + '[System.IO.File]::ReadAllText(''' + EscapaXml(Witness) +
      '''))</Fixture></PropertyGroup><Target Name="Fixture" BeforeTargets="Build"><Message Text="$(Fixture)" ' +
          'Importance="High"/></Target>'],
    ['propiedad-thinspace', '<PropertyGroup><Fixture>$(' + #8201 + '[System.IO.File]::ReadAllText(''' + EscapaXml(Witness) +
      '''))</Fixture></PropertyGroup><Target Name="Fixture" BeforeTargets="Build"><Message Text="$(Fixture)" ' +
          'Importance="High"/></Target>'],
    ['propiedad', '<PropertyGroup><Fixture>$([System.IO.File]::ReadAllText(''' + EscapaXml(Witness) +
      '''))</Fixture></PropertyGroup><Target Name="Fixture" BeforeTargets="Build"><Message Text="$(Fixture)" ' +
          'Importance="High"/></Target>'],
    ['msbuild', '<Target Name="Fixture" BeforeTargets="Build"><MSBuild Projects="' + EscapaXml(Nested) +
      '" Targets="Fixture"/></Target>'],
    ['readlinesfromfile', '<Target Name="Fixture" BeforeTargets="Build"><ReadLinesFromFile File="' + EscapaXml(Witness) +
      '"><Output TaskParameter="Lines" ItemName="FixtureLines"/></ReadLinesFromFile><Message Text="@(FixtureLines)" ' +
          'Importance="High"/></Target>'],
    ['propiedad-entidad', '<PropertyGroup><Fixture>&#36;([System.IO.File]::ReadAllText(''' + EscapaXml(Witness) +
      '''))</Fixture></PropertyGroup><Target Name="Fixture" BeforeTargets="Build"><Message Text="$(Fixture)" ' +
          'Importance="High"/></Target>'],
    ['propiedad-espacio', '<PropertyGroup><Fixture>$( [System.IO.File]::ReadAllText(''' + EscapaXml(Witness) +
      '''))</Fixture></PropertyGroup><Target Name="Fixture" BeforeTargets="Build"><Message Text="$(Fixture)" ' +
          'Importance="High"/></Target>']];
  for var Fila in Filas1 do
  begin
    var Name := Fila[0];
    var Extra := Fila[1];
    EscribeCrudo(Path, #$EF#$BB#$BF + AUtf8(Normal.Replace('</Project>', Extra + '</Project>')));
    R := Llama('delphi_build', ['project', Path, 'platform', 'Win64', 'verbosity', 'normal'], 600);
    Check(Name + ': la puerta rechaza antes de evaluar', Rechazado(R) and Es(R, SR_BUILD_HAZARD_FMT), Copy(R, 1, 500));
    Check(Name + ': no lee ni devuelve el testigo', not R.Contains(Marker), Cola(R, 800));
  end;
  EscribeCrudo(Path, #$EF#$BB#$BF + AUtf8(Normal));
  R := Llama('delphi_build', ['project', Path, 'platform', 'Win64'], 600);
  Check('control ordinario compila', TJson.De(R)['success'].Si, Copy(R, 1, 250));
end;

initialization
  Apunta('build_evaluacion', 'build evaluacion y proyectos anidados', TBuildEvaluacion);

end.
