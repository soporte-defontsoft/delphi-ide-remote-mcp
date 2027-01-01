unit Bat.Config1181;

{ 1.18.1 - el nombre de una configuracion llega a la linea de cmd.exe del
  build por delphi_build Y por delphi_test.

  4.8, revision de la jaula de la 1.18.1: la puerta universal juzgaba config
  solo para delphi_build (BuildArgDenied); delphi_test compila por el mismo
  RunMsBuild y su unico control era ConfigDesconocida, que con un .dproj sin
  <BuildConfiguration> lo aceptaba todo, y con uno que DECLARA el nombre raro
  tambien - y el valor iba sin comillas a /p:Config=. Ahora UNA regla del
  nombre (Lsp.Dproj.NombreDeConfigNoValido) en la puerta, para las dos tools, y
  en el fondo (ConfigDesconocida, por donde pasan las dos antes de la linea).

  El valor de prueba es 'Debug;Release': un ';' dentro de /p: es OTRA propiedad
  para msbuild y no ejecuta nada aunque el arreglo falte - la roja no corre
  nada ajeno. La contraprueba: un nombre limpio con espacio sigue valiendo, y
  ahora compila (sin comillas msbuild lo partia en dos argumentos).

  De tests\python\test_config_1181.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  MALA = 'Debug;Release';

type
  TConfig1181 = class(TPrueba)
  strict private
    function Proyecto(const Nombre: string): string;
    procedure Reescribe(out ASale1: string; out ASale2: string; const Dproj: string; const Cambio: TFunc<string, string>);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TConfig1181.SitioDelExe: string;
begin
  Result := '';
end;

function TConfig1181.Proyecto(const Nombre: string): string;
begin
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', Base + '\' + Nombre]);
  Check(Format('%s creado', [Nombre]), Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Result := Base + '\' + Nombre + '\' + Nombre + '.dproj';
end;

procedure TConfig1181.Reescribe(out ASale1: string; out ASale2: string; const Dproj: string; const Cambio: TFunc<string,
  string>);
begin
  var B := Crudo(Dproj);
  var Bom := B.StartsWith('ï»¿');
  var X := SinMarca(DeUtf8(B));
  var Y := Cambio(X);
  EscribeCrudo(Dproj, IfThen(Bom, 'ï»¿', '') + AUtf8(Y));
  ASale1 := X;
  ASale2 := Y;
end;

procedure TConfig1181.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_ALLOW_TESTS=1'], 600);
  // 1. un .dproj que NO declara configuraciones: ConfigDesconocida lo aceptaba todo ----
  var SIN := Proyecto('SinCfgTest');
  var Antes: string;
  var Despues: string;
  Reescribe(Antes, Despues, SIN, function(X: string): string
begin
  Result := TRegEx.Replace(X, '\s*<BuildConfiguration\b.*?</BuildConfiguration>', '', [roSingleLine]);
end);
  Check('el .dproj ya no declara configuraciones (sin esto la roja no mide el hueco)',
    Antes.Contains('<BuildConfiguration') and not Despues.Contains('<BuildConfiguration'), '');
  var R := Llama('delphi_test', ['command', 'run', 'project', SIN, 'config', MALA], 900);
  Check('C1 delphi_test config con ";" en un proyecto SIN configuraciones: BUILD-015, nada compilado', Rechazado(R) and
    Es(R, SR_BUILD_CONFIG_FMT), Copy(R, 1, 300));
  // 2. un .dproj que DECLARA ese nombre: HasConfig decia que si
  var CON_ := Proyecto('RaroCfgTest');
  var Nada1, Nada2: string;
  Reescribe(Nada1, Nada2, CON_,
    function(X: string): string
    begin
      Result := StringReplace(X, '<BuildConfiguration Include="Debug">', '<BuildConfiguration Include="' + MALA + '">', []);
    end);
  Check('el .dproj declara la configuracion rara',
    TextoUtf8(CON_).Contains(Format('<BuildConfiguration Include="%s">', [MALA])), '');
  R := Llama('delphi_test', ['command', 'run', 'project', CON_, 'config', MALA], 900);
  Check('C2 delphi_test config con ";" que el proyecto DECLARA: BUILD-015 igual', Rechazado(R) and Es(R, SR_BUILD_CONFIG_FMT),
    Copy(R, 1, 300));
  // 3. control: delphi_build ya pasaba por la puerta
  R := Llama('delphi_build', ['project', CON_, 'config', MALA], 900);
  Check('C3 control: delphi_build con la misma config, BUILD-015', Rechazado(R) and Es(R, SR_BUILD_CONFIG_FMT),
    Copy(R, 1, 300));
  // 4. contraprueba: un nombre limpio con espacio vale y compila
  var ESP := Proyecto('EspacioCfgTest');
  var Nada3, Nada4: string;
  Reescribe(Nada3, Nada4, ESP,
    function(X: string): string
    begin
      Result := StringReplace(X, '<BuildConfiguration Include="Release">', '<BuildConfiguration Include="Release Plus">', []);
    end);
  R := Llama('delphi_build', ['project', ESP, 'config', 'Release Plus'], 900);
  Check('C4 contraprueba: config "Release Plus" declarada NO es BUILD-015', not Es(R, SR_BUILD_CONFIG_FMT), Copy(R, 1, 300));
  // ...y COMPILA (lo que promete la cabecera): las ausencias solas pasaban con un timeout o con un build que cayera por otra
  // cosa (revisor de baterias, 18-oct-2026)
  Check('C4b ...y msbuild la recibe en UN argumento (sin comillas: MSB1008, dos proyectos) y compila',
    not R.Contains('MSB1008') and not Fallo(R) and TJson.De(R)['success'].Si, Copy(R, 1, 600));
  Cierra(Srv);
end;

initialization
  Apunta('config_1181', 'config 1.18.1 battery', TConfig1181);

end.
