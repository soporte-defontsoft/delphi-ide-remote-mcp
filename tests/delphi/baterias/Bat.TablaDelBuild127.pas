unit Bat.TablaDelBuild127;

{ A2 de la 1.27: UNA tabla para lo que el build ve de fuera del .dproj, la del IDE.

  Medido el 3-nov-2026 en el IDE (una sonda del sandbox que David compilo en el IDE): el cuerpo del
  .dproj ve $(BDSLIB), $(BDSUSERDIR), $(BDSCatalogRepository), $(BDSCatalogRepositoryAllUsers),
  $(BDSPLATFORMSDKSDIR) y $(BDSBIN), con los mismos valores que la tabla del IDE del servidor
  (IdeMacroVars). Nuestro msbuild solo recibia rsvars.bat y en su cuerpo valian vacio: add-searchpath
  aceptaba $(BDSLIB)\$(Platform)\release ("verify with delphi_build") y delphi_build lo negaba con
  BUILD-050 (leia \Win64\release). Y add-searchpath nunca resolvia $(Config) (CFG-017 siempre, con la
  carpeta delante: el ..\lib\$(Platform)\$(Config) que escribe el IDE para los .dcu de un componente)
  ni $(Platform) sin platform=.

    T1 add-searchpath platform=Win64 $(BDSLIB)\$(Platform)\release y delphi_build Win64 Release:
       compila (ROJA: BUILD-050)
    T2 lo que dcc recibe es lo que la puerta juzgo: con $(BDSLIB)\$(Platform)\release\<sonda> en el
       search path, la linea de dcc (verbosity=verbose) lleva <lib del IDE>\Win64\release\<sonda>
       (ROJA: BUILD-050; msbuild la leia vacia)
    T3 add-searchpath platform=Win64 lib\$(Config) con lib\Debug y lib\Release: aceptado (ROJA: CFG-017)
    T4 add-searchpath sin plataforma lib\$(Platform) con lib\Win32 y lib\Win64: aceptado (ROJA: CFG-017)
    T5 add-searchpath platform=Win64 nada\$(Platform)\$(Config) sin ninguna de sus carpetas: CFG-147
       nombrando las DOS (Win64\Debug y Win64\Release) y el .dproj intacto (ROJA: CFG-017, la macro no se
       resolvia; y luego CFG-018 nombraba solo la de Debug: A10 de la 1.27, del dirigido de Hermes)
    T6 add-searchpath $(APPDATA)\x: CFG-148, que dice que el entorno del servidor no se resuelve y manda
       a set-property; el valor de APPDATA en ninguna parte y el .dproj intacto (ROJA: CFG-017 "unknown
       macro", A10 de la 1.27)

  De tests\python\test_tabla_del_build_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  SONDA = 'SondaTabla127';

type
  TTablaDelBuild127 = class(TPrueba)
  strict private
    Dproj: string;
    Srv_: TCliente;
    function Config(const Comando: string; const Campos: array of const): string;
    function Build(const Verbosity: string = 'quiet'): string;
    function Compila(const R: string): Boolean;
    function LeeUno: string;
  public
    procedure Mide; override;
  end;

function TTablaDelBuild127.Config(const Comando: string; const Campos: array of const): string;
begin
  var Args := Obj(['project', Dproj, 'command', Comando]);
  Anade(Args, Campos);
  Result := Srv_.Call('delphi_config', Args);
end;

function TTablaDelBuild127.Build(const Verbosity: string = 'quiet'): string;
begin
  Result := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Release', 'verbosity', Verbosity],
    600);
end;

function TTablaDelBuild127.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TTablaDelBuild127.LeeUno: string;
begin
  Exit(TextoUtf8(Dproj));
end;

procedure TTablaDelBuild127.Mide;
begin
  Srv_ := Arranca([], 600);
  var D := Jaula + '\cons';
  var R := Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'Cons', 'dir', D]);
  Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Dproj := D + '\Cons.dproj';
  var Original := LeeUno;
  R := Config('add-searchpath', ['platform', 'Win64', 'path', '$(BDSLIB)\$(Platform)\release']);
  var Rb := Build;
  // T1, T3, T4: not mc.fallo, no not rechazado, que deja pasar un INTERNAL (revisor de baterias de la 1.27)
  Check('T1 add-searchpath $(BDSLIB)\$(Platform)\release y delphi_build Win64 Release: compila', not Fallo(R) and
    LeeUno.Contains('$(BDSLIB)\$(Platform)\release') and Compila(Rb), Dice([Copy(R, 1, 200), Copy(Rb, 1, 300)]));
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(Original));
  R := Config('set-property', ['name', 'DCC_UnitSearchPath', 'value',
    Format('$(BDSLIB)\$(Platform)\release\%s;$(DCC_UnitSearchPath)', [SONDA])]);
  Rb := Build('verbose');
  var LoDelBuild := TJson.De(Rb)['outputTail'].Txt;
  if LoDelBuild = '' then
    LoDelBuild := Rb;
  var Salida := LoDelBuild.ToLower;
  Check('T2 la linea de dcc lleva <lib del IDE>\Win64\release\<sonda>: msbuild ve $(BDSLIB) como la puerta', Compila(Rb) and
    Salida.Contains('\lib\win64\release\' + SONDA.ToLower), Copy(Rb, 1, 300));
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(Original));
  for var C in ['Debug', 'Release'] do
    CreaCarpeta(D + '\lib\' + C);
  R := Config('add-searchpath', ['platform', 'Win64', 'path', 'lib\$(Config)']);
  Check('T3 add-searchpath platform=Win64 lib\$(Config) con lib\Debug y lib\Release: aceptado', not Fallo(R) and
    LeeUno.Contains('lib\$(Config)'), Copy(R, 1, 300));
  for var P in ['Win32', 'Win64'] do
    CreaCarpeta(D + '\lib\' + P);
  R := Config('add-searchpath', ['path', 'lib\$(Platform)']);
  Check('T4 add-searchpath sin plataforma lib\$(Platform) con lib\Win32 y lib\Win64: aceptado', not Fallo(R) and
    LeeUno.Contains('lib\$(Platform)'), Copy(R, 1, 300));
  var Antes := LeeUno;
  R := Config('add-searchpath', ['platform', 'Win64', 'path', 'nada\$(Platform)\$(Config)']);
  Check('T5 nada\$(Platform)\$(Config) sin ninguna de sus carpetas: CFG-147 con las dos y el .dproj intacto', Rechazado(R) and
    Es(R, SR_CONFIG_PATH_MISSING_VARIAS_FMT) and R.Replace('\\', '\').Contains('nada\Win64\Debug') and
    R.Replace('\\', '\').Contains('nada\Win64\Release') and (LeeUno = Antes), Copy(R, 1, 300));
  // el valor de APPDATA, con una MARCA unica: 'roaming' a secas no salia con un APPDATA que no lo llevara, y la respuesta va
  // enmascarada. Un servidor aparte, para no tocar el entorno de los builds de arriba (revisor de baterias de la 1.27)
  var Marca := 'appdata-marca-t6-127';
  var Appdata6 := Base + '\' + Marca;
  CreaCarpeta(Appdata6);
  var Srv6: TCliente := Arranca(['APPDATA=' + Appdata6], 120);
  R := Srv6.Call('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'platform', 'Win64', 'path', '$(APPDATA)\x']);
  Check('T6 $(APPDATA)\x: CFG-148, sin el valor de APPDATA, manda a set-property, el .dproj intacto', Rechazado(R) and
    Es(R, SR_CONFIG_PATH_MACRO_DESCONOCIDA_FMT) and R.Contains('set-property') and not R.ToLower.Contains(Marca) and
    (LeeUno = Antes), Copy(R, 1, 300));
end;

initialization
  Apunta('tabla_del_build_127', 'una tabla para lo que el build ve de fuera del .dproj 1.27 (A2)', TTablaDelBuild127);

end.
