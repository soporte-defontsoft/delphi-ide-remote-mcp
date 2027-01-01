unit Bat.BuildTestConfig118;

{ Paridad de validacion de delphi_test con delphi_build (revisor 1.18.1, zona jaula).

  delphi_build sanea config/platform en la puerta (BuildArgDenied, Lsp.JuecesDeArgumentos.pas):
  platform por la whitelist exacta (CanonicalPlatform) y config por un charset que
  no admite metacaracteres. delphi_test NO pasa por esa puerta (BuildArgDenied solo
  se aplica a delphi_build, Lsp.JuecesDeArgumentos.pas): su unico control de config es
  ConfigDesconocida (Lsp.Dproj.pas), que no restringe nada cuando el .dproj no
  declara <BuildConfiguration> (la condicion es "Length(Configs)>0 and not
  HasConfig(...)"). Y config termina sin entrecomillar en la linea de msbuild
  (Lsp.BuildRunner.pas ~1709, /p:Config=%s /p:Platform=%s), bajo un Job Object que
  no aisla el sistema de ficheros.

  Esta bateria exige que delphi_test trate config/platform IGUAL que delphi_build:
  una config/platform con metacaracteres, sobre un proyecto SIN configuraciones
  declaradas, tiene que ser RECHAZADA y no producir NINGUN efecto. Control: la
  misma entrada en delphi_build ya se rechaza, y un proyecto CON configuraciones
  tambien (ConfigDesconocida por nombre exacto). platform ya esta a salvo
  (whitelist exacta) y se vigila que siga.

  El efecto observable de prueba (si algo se colara) es crear un fichero VACIO
  dentro de la carpeta de la bateria (copy nul <relativo>), con el servidor
  lanzado con cwd en esa carpeta: nada real, nada fuera de mc.RAIZ. Con el arreglo
  no se crea nada (se rechaza antes). Mutante: quitado el arreglo, el fichero
  aparece y la bateria se pone roja.

  Margenes amplios; si no hay RAD Studio sale SIN_CHECKS (no en falso verde); si
  delphi_create no deja los proyectos, FAIL. Limpia su carpeta al acabar.

  De tests\python\test_build_test_config_118.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  MK_TEST = 'marcador-test.txt';
  MK_BUILD = 'marcador-build.txt';
  MK_CON = 'marcador-concfgs.txt';

type
  TBuildTestConfig118 = class(TPrueba)
  strict private
    JaulaSuya: string;
    function Inj(const Marker: string): string;
    procedure Crea(out ASale1: string; out ASale2: string; const Nombre: string; QuitarConfigs: Boolean);
    function RadNo(const Txt: string): Boolean;
    function Corto(const T: string; N: Integer = 200): string;
  public
    procedure Mide; override;
  end;

function TBuildTestConfig118.Inj(const Marker: string): string;
begin
  // '&' encadena un comando SIN redireccion (copy nul crea un fichero vacio; nada de < > : " | ? *, que son los caracteres que
  // si frena la jaula de rutas); 'rem' se come el resto de la linea
  Result := Format('Debug & copy nul %s & rem ', [Marker]);
end;

procedure TBuildTestConfig118.Crea(out ASale1: string; out ASale2: string; const Nombre: string; QuitarConfigs: Boolean);
begin
  var D := JaulaSuya + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'dir', D, 'name', Nombre]);
  var Hit := Ficheros(D, Nombre + '.dproj', True);
  if Hit = nil then
  begin
    ASale1 := '';
    ASale2 := R;
    Exit;
  end;
  var Dproj := Hit[0];
  if QuitarConfigs then
  begin
    var Xml := TextoUtf8(Dproj);
    // renombrar la etiqueta deja Configs VACIO (el lector busca <BuildConfiguration Include=...>); el proyecto sigue
    // compilando Debug
    Escribe(Dproj, Crlf(TRegEx.Replace(Xml, 'BuildConfiguration', 'BC_SIN')));
  end;
  ASale1 := Dproj;
  ASale2 := R;
end;

function TBuildTestConfig118.RadNo(const Txt: string): Boolean;
begin
  Result := Txt.Contains(SE_BUILD_RAD_STUDIO_INSTALLATION_DISCOVERED);
end;

function TBuildTestConfig118.Corto(const T: string; N: Integer = 200): string;
begin
  Result := Copy(string.Join(' ', Palabras(T)), 1, N);
end;

procedure TBuildTestConfig118.Mide;
begin
  JaulaSuya := Jaula;
  var Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  // marcadores RELATIVOS: el build corre con el cwd del servidor, que aqui es WORK, asi que un 'copy nul <rel>' colado caeria
  // DENTRO de la carpeta de la bateria
  for var M in [MK_TEST, MK_BUILD, MK_CON] do
  begin
    var P := Base + '\' + M;
    if Existe(P) then
      Borra(P);
  end;
  var Skip: string := '';
  // cwd=WORK: donde caeria un marcador relativo (dentro de la bateria)
  Arranca(['DELPHI_MCP_ALLOW_TESTS=1', 'LOCALAPPDATA=' + Appdata], 240, Base);
  // el nombre tiene que decir test/tests/spec para que sea un proyecto de test el agujero: sin <BuildConfiguration>
  var Psin: string;
  var Rs: string;
  Crea(Psin, Rs, 'TestSinCfg', True);
  // control: con configuraciones
  var Pcon: string;
  var Rc: string;
  Crea(Pcon, Rc, 'TestConCfg', False);
  if (Psin = '') or (Pcon = '') then
  begin
    // que delphi_create no deje los proyectos, o que no salgan como se plantan, es un fallo (del servidor o del fixture), no
    // un salto: salia SIN CHECKS y en verde (revisor de baterias de la 1.27)
    Check('fixture: delphi_create deja los dos proyectos', False, Format('%s %s', [Corto(Rs, 80), Corto(Rc, 80)]));
  end
  else
  begin
    var SinOk := not TextoUtf8(Psin).Contains('BuildConfiguration Include');
    var ConOk := TextoUtf8(Pcon).Contains('BuildConfiguration Include');
    // sonda de RAD Studio con la primera construccion
    var Primera := Llama('delphi_test', ['command', 'run', 'project', Psin, 'config', Inj(MK_TEST), 'platform', 'Win64'], 240);
    if RadNo(Primera) then
      Skip := 'no hay RAD Studio en esta maquina'
    else if not (SinOk and ConOk) then
      Check('fixture: TestSinCfg sin configuraciones y TestConCfg con ellas', False,
        Format('sin configs=%s, con configs=%s', [BoolToStr(SinOk, True), BoolToStr(ConOk, True)]))
    else
    begin
      // lo que se exige de delphi_test (revisor de baterias, 18-oct-2026) desde 2an (1.18.2) msbuild va sin cmd.exe: los
      // marcadores ya no pueden aparecer y quedan de guarda. Lo que mide la puerta es SU negativa: la del nombre (BUILD-015) y
      // la de la plataforma (TEST-001); con cualquier rechazo, un AllowTests que dejara de leerse (TEST-020) daba las cinco en
      // verde
      var MkTest := Base + '\' + MK_TEST;
      Check('delphi_test: una config con metacaracteres (proyecto SIN configuraciones) NO produce efecto (ningun ' +
          'fichero creado)', not Existe(MkTest), Format('marcador presente = la config se ejecuto (vulnerable). %s',
        [Corto(Primera)]));
      Check('delphi_test: esa config es RECHAZADA por su nombre (BUILD-015, como en delphi_build)',
        Es(Primera, SR_BUILD_CONFIG_FMT), Corto(Primera));
      // ";" -> propiedades de msbuild: tiene que rechazarse igual
      var OutSemic := Llama('delphi_test', ['command', 'run', 'project', Psin, 'config', 'Debug;ZZZ=1', 'platform', 'Win64'],
        240);
      Check('delphi_test: un ";" en config (propiedad extra de msbuild) es RECHAZADO por su nombre',
        Es(OutSemic, SR_BUILD_CONFIG_FMT), Corto(OutSemic));
      // platform ya esta a salvo (whitelist exacta): se vigila que siga
      var OutPlat := Llama('delphi_test', ['command', 'run', 'project', Psin, 'config', 'Debug', 'platform', 'Win64;ZZZ=1'],
        60);
      Check('delphi_test: una platform fuera de la whitelist exacta es RECHAZADA (TEST-001)',
        Es(OutPlat, SR_TEST_PLATFORM_UNKNOWN_FMT), Corto(OutPlat));
      // CONTROL 1: delphi_build con la MISMA entrada ya se rechaza
      var MkBuild := Base + '\' + MK_BUILD;
      var OutB := Llama('delphi_build', ['project', Psin, 'config', Inj(MK_BUILD), 'platform', 'Win64'], 60);
      Check('control: delphi_build con la misma config -> RECHAZADA por su nombre y sin efecto',
        Es(OutB, SR_BUILD_CONFIG_FMT) and not Existe(MkBuild), Corto(OutB));
      // CONTROL 2: proyecto CON configuraciones -> rechazado por nombre
      var MkCon := Base + '\' + MK_CON;
      var OutC := Llama('delphi_test', ['command', 'run', 'project', Pcon, 'config', Inj(MK_CON), 'platform', 'Win64'], 240);
      // con metacaracteres salta antes la regla de los caracteres (BUILD-015); el "nombre exacto" se mide con uno limpio que
      // el proyecto no declara
      Check('control: delphi_test con un proyecto CON configuraciones -> RECHAZADA por su nombre y sin efecto',
        Es(OutC, SR_BUILD_CONFIG_FMT) and not Existe(MkCon), Corto(OutC));
      var OutN := Llama('delphi_test', ['command', 'run', 'project', Pcon, 'config', 'Inventada', 'platform', 'Win64'], 240);
      Check('control: ...y una limpia que no declara: CFG-107 (nombre exacto)', Abre(OutN, SR_TEST_CONFIG_FMT) and
        OutN.Contains('Inventada'), Corto(OutN));
    end;
  end;
  if Skip <> '' then
    NoMide(Skip);
end;

initialization
  Apunta('build_test_config_118', 'build: delphi_test config/platform como delphi_build (1.18.1)', TBuildTestConfig118);

end.
