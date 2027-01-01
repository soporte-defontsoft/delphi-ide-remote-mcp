unit Bat.BuildListaMacro1215;

{ Lo que un macro expande a una LISTA se juzga trozo a trozo (1.21.5). El IDE
  cierra la lista de paquetes de todo proyecto con $(DCC_UsePackage); hasta la
  1.21.4 la puerta del build (LecturasDelBuildDenegadas) expandia ese macro a la
  lista entera y la juzgaba como UNA ruta relativa, negada en cuanto carpeta +
  lista pasaban de MAX_PATH: todo proyecto real con mas de ~25 paquetes caia con
  BUILD-050 citando $(DCC_UsePackage) (medido el 21-oct-2026 en un proyecto FMX
  real; aislado con un probe: 217 caracteres pasaban, 313 no, 1599 sin macro si).
  Ahora lo expandido se parte por ';' como el valor escrito y cada trozo se juzga
  solo; un trozo de fuera se sigue negando.

  Fixture: un proyecto de consola (delphi_create) con una DCC_UsePackage en su
  grupo base (N nombres de paquete pkgNNNN, inertes para un build de consola);
  se compila Win64 Release.

    M0 control: el proyecto recien creado compila
    M1 25 nombres + $(DCC_UsePackage) (217 caracteres): compila (ya compilaba)
    M2 37 nombres + $(DCC_UsePackage) (313 caracteres): compila
    M3 200 nombres SIN macro (1599 caracteres): compila (ya compilaba)
    M4 la forma del IDE a dos niveles: 40 en la base y 40 mas + $(DCC_UsePackage)
       en el grupo de Win64: compila
    M5 guarda: un search path que expande a la lista de carpetas del PATH del
       servidor ($(Path), fuera de la jaula): BUILD-050 citando el elemento. En la
       1.21.4 COMPILABA: la lista entera parecia un texto con ':' y barras detras,
       lo que la puerta toma por una URL y no juzga; trozo a trozo, cada carpeta
       de fuera se niega
    M6 guarda: lib;$(DCC_UnitSearchPath) en la base y $(DCC_UnitSearchPath) solo en
       el grupo de Win64, con lib dentro: compila
    M7 guarda (revisor C): un macro que expande a "dentro;fuera" en un search path:
       BUILD-050 citando el elemento (el trozo de fuera se niega aunque no sea el
       primero); su gemelo que expande a "dentro;dentro" compila. Era un macro del
       ENTORNO que ponia esta bateria; desde la D5 de la 1.35 eso no llega al build
       (Windows no se lo da a la cuenta del servidor: M7c, ROJA contra 41e0f2fd), y
       el troceado, que es el mismo, se mide con una propiedad del proyecto

  M2, M4, M5 y M7 son ROJAS contra 1.21.4 (pasar su exe como argumento): M2 y M4
  con BUILD-050 citando $(DCC_UsePackage), M5 y M7 compilando lo que no debian
  (la lista entera con una letra de unidad dentro parecia una URL). M7 es ademas
  la guarda del troceado: con un Juzga que mirase solo el primer trozo, pasaria.

  De tests\python\test_build_lista_macro_1215.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  BASE_COND = '''$(Base)''!=''''';
  WIN64_COND = '''$(Base_Win64)''!=''''';

type
  TBuildListaMacro1215 = class(TPrueba)
  strict private
    procedure Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
    procedure Guarda(const Proyecto: string; const Xml: string; const Payload: string);
    function Grupo(const Condicion: string; const Elemento: string): string;
    function Paquetes(N: Integer; Desde: Integer = 0; Macro: Boolean = True): string;
    function Build(const Proyecto: string): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): Boolean;
    function LecturaFuera(const R: string; const Elemento: string): Boolean;
  public
    procedure Mide; override;
  end;

{ Un proyecto de consola nuevo (delphi_create) en su carpeta: (carpeta, .dproj, xml). }
procedure TBuildListaMacro1215.Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
var
  Xml: string;
begin
  var Dir := Base + '\' + Nombre;
  var Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check(Nombre + ': fixture creada', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
  var Proyecto := Dir + '\Fixture.dproj';
  Xml := TextoUtf8(Proyecto);
  ASale1 := Dir;
  ASale2 := Proyecto;
  ASale3 := Xml;
end;

procedure TBuildListaMacro1215.Guarda(const Proyecto: string; const Xml: string; const Payload: string);
begin
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Xml.Replace('</Project>', Payload + '</Project>')));
end;

function TBuildListaMacro1215.Grupo(const Condicion: string; const Elemento: string): string;
begin
  Result := Format('<PropertyGroup Condition="%s">%s</PropertyGroup>', [Condicion, Elemento]);
end;

{ La forma del IDE: nombres separados por ; y, si se pide, $(DCC_UsePackage) al final. }
function TBuildListaMacro1215.Paquetes(N: Integer; Desde: Integer = 0; Macro: Boolean = True): string;
begin
  var LosPkg: TArray<string> := nil;
  for var Cual := Desde to Desde + N - 1 do
    LosPkg := LosPkg + [Format('pkg%.4d', [Cual])];
  var LaLista := string.Join(';', LosPkg);
  if Macro then
    LaLista := LaLista + ';$(DCC_UsePackage)';
  Result := Format('<DCC_UsePackage>%s</DCC_UsePackage>', [LaLista]);
end;

function TBuildListaMacro1215.Build(const Proyecto: string): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Release'], 600);
end;

function TBuildListaMacro1215.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TBuildListaMacro1215.Detalle(const R: string): Boolean;
begin
  Result := TJson.De(R)['firstError'].Algo or (Copy(R, 1, 400) <> '');
end;

function TBuildListaMacro1215.LecturaFuera(const R: string; const Elemento: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT) and R.Contains(Format('<%s>', [Elemento]));
end;

procedure TBuildListaMacro1215.Mide;
begin
  // la carpeta lib del fixture 'lista'
  var LIB := Base + '\lista\lib';
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'LM_LISTA=' + LIB + ';' + 'C:\no-existe-1215\lib', 'LM_DENTRO=' + LIB + ';' + Base +
    '\lista'], 600);
  var Dir: string;
  var Proyecto: string;
  var Xml: string;
  Fixture(Dir, Proyecto, Xml, 'lista');
  var R := Build(Proyecto);
  Check('M0 control: el proyecto recien creado compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo(BASE_COND, Paquetes(25)));
  R := Build(Proyecto);
  Check('M1 25 nombres + $(DCC_UsePackage), 217 caracteres: compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo(BASE_COND, Paquetes(37)));
  R := Build(Proyecto);
  Check('M2 37 nombres + $(DCC_UsePackage), 313 caracteres: compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo(BASE_COND, Paquetes(200, 0, False)));
  R := Build(Proyecto);
  Check('M3 200 nombres sin macro, 1599 caracteres: compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo(BASE_COND, Paquetes(40)) + Grupo(WIN64_COND, Paquetes(40, 40)));
  R := Build(Proyecto);
  Check('M4 la forma del IDE a dos niveles (base + Win64, 80 nombres): compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo(BASE_COND, '<DCC_UnitSearchPath>$(Path)</DCC_UnitSearchPath>'));
  R := Build(Proyecto);
  Check('M5 guarda: un search path que expande al PATH del servidor: BUILD-050 (sigue)', LecturaFuera(R, 'DCC_UnitSearchPath'),
    Copy(R, 1, 300));
  CreaCarpeta(Dir + '\lib');
  Guarda(Proyecto, Xml, Grupo(BASE_COND, '<DCC_UnitSearchPath>lib;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>') +
    Grupo(WIN64_COND, '<DCC_UnitSearchPath>$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'));
  R := Build(Proyecto);
  Check('M6 guarda: lib;$(DCC_UnitSearchPath) y el macro solo en Win64, lib dentro: compila', Compila(R),
    BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo(BASE_COND, '<LM_PROPIA>' + LIB +
    ';C:\no-existe-1215\lib</LM_PROPIA><DCC_UnitSearchPath>$(LM_PROPIA)</DCC_UnitSearchPath>'));
  R := Build(Proyecto);
  // (la puerta la juzga donde se ESCRIBE la lista: en su definicion, <LM_PROPIA>)
  Check('M7 guarda: un macro que expande a dentro;fuera: BUILD-050 (el trozo de fuera, el segundo, se niega)',
    LecturaFuera(R, 'LM_PROPIA') and R.Contains('no-existe-1215\lib'), Copy(R, 1, 300));
  Guarda(Proyecto, Xml, Grupo(BASE_COND, '<LM_PROPIA>' + LIB + ';' + Base + '\lista' +
    '</LM_PROPIA><DCC_UnitSearchPath>$(LM_PROPIA)</DCC_UnitSearchPath>'));
  R := Build(Proyecto);
  Check('M7 ...y su gemelo que expande a dentro;dentro: compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo(BASE_COND, '<DCC_UnitSearchPath>$(LM_LISTA)</DCC_UnitSearchPath>'));
  R := Build(Proyecto);
  // (que no llega a msbuild lo miden test_revision3_seguridad_135 T4, test_build_sin_cmd_1182 E3b y test_build_macros_1220 X7;
  // aqui, que tampoco a la puerta: la misma regla, VariableQueVeElBuild)
  Check('M7c un macro del ENTORNO que el servidor recibio de su padre (esta bateria): no llega a la puerta - sin ' +
      'BUILD-050, y compila (D5 de la 1.35; ROJA contra 41e0f2fd: BUILD-050)', not LecturaFuera(R, 'DCC_UnitSearchPath') and
    Compila(R), BoolToStr(Detalle(R), True));
end;

initialization
  Apunta('build_lista_macro_1215', 'build lista macro 1215', TBuildListaMacro1215);

end.
