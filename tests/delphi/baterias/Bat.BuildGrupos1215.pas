unit Bat.BuildGrupos1215;

{ La puerta del build juzga lo que lee LA compilacion pedida (1.21.5). Hasta la
  1.21.4 LecturasDelBuildDenegadas juzgaba cada valor de cada PropertyGroup del
  .dproj, fuera del build que fuese: un keystore que solo lee un build Android64
  Debug (PF_KeyStoreDebug, en el grupo '$(Cfg_1_Android64)'!='' que escribe el IDE)
  tumbaba un build Linux64 o Win64 con BUILD-050, mientras el IDE lo compilaba
  porque nunca lee ese valor (medido el 21-oct-2026 en un proyecto FMX real; un
  agente lo informo el mismo dia). David: "si compilamos de una manera hay que
  evaluar esa manera, no las demas". Lo que no se sabe de que build es se sigue
  juzgando (una de mas es prudencia, una de menos es una puerta).

  Fixture: un proyecto de consola (delphi_create) con los definidores que el IDE
  escribe para Android64 y para las configs de Win64 (sin ellos msbuild tampoco
  evaluaria esos grupos) y un PropertyGroup anadido al final que nombra un
  .keystore de FUERA de las raices (no hace falta que exista: se juzga la ruta);
  se compila Win64 Release (Cfg_2) salvo donde se dice.

    G0 control: el proyecto recien creado compila
    G1 el valor de fuera en la base ('$(Base)'!=''): BUILD-050 (sigue)
    G2 en el grupo de Debug de Android64 ('$(Cfg_1_Android64)'!=''): compila
    G3 en el grupo de Release de Win64 ('$(Cfg_2_Win64)'!=''), el build pedido: BUILD-050
    G4 en el grupo de Debug de Win64 ('$(Cfg_1_Win64)'!=''): compila (otra config)
    G5 en el grupo de valores de Win32 ('$(Base_Win32)'!=''): compila (otra plataforma)
    G6 en un grupo con una condicion que no es del IDE ('$(Foo)'=='bar'): BUILD-050
        (no se sabe de que build es: se juzga)
    G7 en la base, pero con Condition en el ELEMENTO ('$(Platform)'=='Win32'): compila
    G8 la misma, con la plataforma pedida ('$(Platform)'=='Win64'): BUILD-050
    G9 en el grupo de Debug sin plataforma ('$(Cfg_1)'!=''): pidiendo Release compila,
        pidiendo Debug BUILD-050
    G10 la bandera PLANTADA: un grupo sin condicion pone <Cfg_1>true</Cfg_1> y el
        grupo '$(Cfg_1)'!='' lleva el keystore; pidiendo Release, msbuild lo aplica
        (la propiedad esta puesta): BUILD-050 (revisor A, 21-oct: la clasificacion
        por el nombre de la clave lo saltaba)
    G11 una configuracion HIJA del IDE: Debug2 (Cfg_3, CfgParent Cfg_1) cuyo
        definidor pone tambien <Cfg_1>true</Cfg_1>; el keystore en '$(Cfg_1)'!='';
        pidiendo Debug2, msbuild lee los valores de Debug: BUILD-050
    G12 la clave de BuildConfiguration RENOMBRADA (Release -> Cfg_9) sin tocar los
        grupos: el grupo '$(Cfg_2)'!='' sigue siendo el de Release para msbuild (su
        definidor lo pone por '$(Config)'=='Release'): BUILD-050
    G13 que msbuild LEE de verdad el grupo de G10 (no solo que la puerta lo juzga):
        una unidad que solo esta en FUERA, en el search path de ese grupo; con la
        puerta de 4db0099 compilaba (dcc la encontro: msbuild evaluo el grupo);
        ahora BUILD-050 citando DCC_UnitSearchPath

  G2, G4, G5, G7 y la primera mitad de G9 son ROJAS contra 1.21.4 (pasar su exe
  como argumento); G10, G11, G12 y G13 son ROJAS contra 4db0099 (la primera forma
  de esta puerta, por el nombre de la clave: compilaban, y G13 compilando - la
  unidad de FUERA encontrada por ese search path - es la prueba de que msbuild
  lee el grupo).

  De tests\python\test_build_grupos_1215.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBuildGrupos1215 = class(TPrueba)
  strict private
    Definidores: string;
    Keystore: string;
    procedure Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
    function Definidor(const Plataforma: string; const Clave: string): string;
    procedure Guarda(const Proyecto: string; const Xml: string; const Payload: string);
    function Grupo(const Condicion: string; Elemento: string = ''): string;
    function Build(const Proyecto: string; const Config: string = 'Release'): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): Boolean;
    function LecturaFuera(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

{ Un proyecto de consola nuevo (delphi_create) en su carpeta: (carpeta, .dproj, xml). }
procedure TBuildGrupos1215.Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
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

{ El grupo DEFINIDOR que el IDE escribe para una plataforma y una clave (Base o Cfg_N): sin el, msbuild nunca pone Cfg_N_X y los grupos de valores de ese build no se evaluan. }
function TBuildGrupos1215.Definidor(const Plataforma: string; const Clave: string): string;
begin
  var Hijos := Format('<%s_%s>true</%s_%s><CfgParent>%s</CfgParent>', [Clave, Plataforma, Clave, Plataforma, Clave]);
  if Clave <> 'Base' then
    Hijos := Hijos + Format('<%s>true</%s>', [Clave, Clave]);
  Hijos := Hijos + '<Base>true</Base>';
  Result := Format('<PropertyGroup Condition="(''$(Platform)''==''%s'' and ''$(%s)''==''true'') or ' +
      '''$(%s_%s)''!=''''">%s</PropertyGroup>', [Plataforma, Clave, Clave, Plataforma, Hijos]);
end;

procedure TBuildGrupos1215.Guarda(const Proyecto: string; const Xml: string; const Payload: string);
begin
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Xml.Replace('</Project>', Definidores + Payload + '</Project>')));
end;

{ Un PropertyGroup con esa Condition ('' = sin ella) y, dentro, el keystore de fuera (o el elemento dado). }
function TBuildGrupos1215.Grupo(const Condicion: string; Elemento: string = ''): string;
begin
  if Elemento = '' then
    Elemento := Format('<PF_KeyStoreDebug>%s</PF_KeyStoreDebug>', [EscapaXml(Keystore)]);
  var Cond := IfThen((Condicion <> ''), Format(' Condition="%s"', [Condicion]), '');
  Result := Format('<PropertyGroup%s>%s</PropertyGroup>', [Cond, Elemento]);
end;

function TBuildGrupos1215.Build(const Proyecto: string; const Config: string = 'Release'): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', Config], 600);
end;

function TBuildGrupos1215.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TBuildGrupos1215.Detalle(const R: string): Boolean;
begin
  Result := TJson.De(R)['firstError'].Algo or (Copy(R, 1, 400) <> '');
end;

function TBuildGrupos1215.LecturaFuera(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT) and R.Contains('<PF_KeyStoreDebug>');
end;

procedure TBuildGrupos1215.Mide;
var
  Fuente: string;
begin
  // FUERA de la raiz del servidor (DELPHI_MCP_ROOTS = BASE), hermana de BASE
  var Fuera := OtraCarpeta('build-grupos-fuera');
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  Keystore := Fuera + '\x.keystore';
  // los definidores que el IDE escribe en un proyecto con Android64 y con valores por config en Win64 (el de delphi_create
  // solo trae Base_Win32, Base_Win64, Cfg_1, Cfg_1_Win32 y Cfg_2)
  Definidores := Definidor('Android64', 'Base') + Definidor('Android64', 'Cfg_1') + Definidor('Win64', 'Cfg_1') +
    Definidor('Win64', 'Cfg_2');
  var Dir: string;
  var Proyecto: string;
  var Xml: string;
  Fixture(Dir, Proyecto, Xml, 'grupos');
  var R := Build(Proyecto);
  Check('G0 control: el proyecto recien creado compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo('''$(Base)''!='''''));
  R := Build(Proyecto);
  Check('G1 el keystore de fuera en la base: BUILD-050 (sigue)', LecturaFuera(R), Copy(R, 1, 300));
  Guarda(Proyecto, Xml, Grupo('''$(Cfg_1_Android64)''!='''''));
  R := Build(Proyecto);
  Check('G2 en el grupo de Debug de Android64: un build Win64 Release compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo('''$(Cfg_2_Win64)''!='''''));
  R := Build(Proyecto);
  Check('G3 en el grupo de Release de Win64 (el build pedido): BUILD-050', LecturaFuera(R), Copy(R, 1, 300));
  Guarda(Proyecto, Xml, Grupo('''$(Cfg_1_Win64)''!='''''));
  R := Build(Proyecto);
  Check('G4 en el grupo de Debug de Win64 (otra config): compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo('''$(Base_Win32)''!='''''));
  R := Build(Proyecto);
  Check('G5 en el grupo de valores de Win32 (otra plataforma): compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo('''$(Foo)''==''bar'''));
  R := Build(Proyecto);
  Check('G6 en un grupo con una condicion que no es del IDE: BUILD-050 (no se sabe, se juzga)', LecturaFuera(R),
    Copy(R, 1, 300));
  Guarda(Proyecto, Xml, Grupo('''$(Base)''!=''''',
    Format('<PF_KeyStoreDebug Condition="''$(Platform)''==''Win32''">%s</PF_KeyStoreDebug>', [EscapaXml(Keystore)])));
  R := Build(Proyecto);
  Check('G7 la Condition en el ELEMENTO, de otra plataforma: compila', Compila(R), BoolToStr(Detalle(R), True));
  Guarda(Proyecto, Xml, Grupo('''$(Base)''!=''''',
    Format('<PF_KeyStoreDebug Condition="''$(Platform)''==''Win64''">%s</PF_KeyStoreDebug>', [EscapaXml(Keystore)])));
  R := Build(Proyecto);
  Check('G8 la Condition en el elemento, de la plataforma pedida: BUILD-050', LecturaFuera(R), Copy(R, 1, 300));
  Guarda(Proyecto, Xml, Grupo('''$(Cfg_1)''!='''''));
  R := Build(Proyecto, 'Release');
  Check('G9 en el grupo de Debug sin plataforma, pidiendo Release: compila', Compila(R), BoolToStr(Detalle(R), True));
  R := Build(Proyecto, 'Debug');
  Check('G9 ...y pidiendo Debug: BUILD-050', LecturaFuera(R), Copy(R, 1, 300));
  Guarda(Proyecto, Xml, '<PropertyGroup><Cfg_1>true</Cfg_1></PropertyGroup>' + Grupo('''$(Cfg_1)''!='''''));
  R := Build(Proyecto, 'Release');
  Check('G10 la bandera Cfg_1 plantada sin condicion: el grupo de Debug se aplica en Release: BUILD-050', LecturaFuera(R),
    Copy(R, 1, 300));
  var Hija := '<ItemGroup><BuildConfiguration ' +
      'Include="Debug2"><Key>Cfg_3</Key><CfgParent>Cfg_1</CfgParent></BuildConfiguration></ItemGroup><PropertyGroup ' +
      'Condition="''$(Config)''==''Debug2'' or ' +
      '''$(Cfg_3)''!=''''"><Cfg_3>true</Cfg_3><CfgParent>Cfg_1</CfgParent><Cfg_1>true</Cfg_1><Base>true</Base></PropertyGroup>';
  Guarda(Proyecto, Xml, Hija + Grupo('''$(Cfg_1)''!='''''));
  R := Build(Proyecto, 'Debug2');
  Check('G11 una configuracion hija (Debug2 de Debug): los valores de Debug se leen: BUILD-050', LecturaFuera(R),
    Copy(R, 1, 300));
  var Renombrado := Xml.Replace('<Key>Cfg_2</Key>', '<Key>Cfg_9</Key>');
  Exige(Renombrado <> Xml, 'renombrado != xml');
  Guarda(Proyecto, Renombrado, Grupo('''$(Cfg_2)''!='''''));
  R := Build(Proyecto, 'Release');
  Check('G12 la clave de Release renombrada en BuildConfiguration: el grupo Cfg_2 sigue siendo el suyo: BUILD-050',
    LecturaFuera(R), Copy(R, 1, 300));
  Escribe(Fuera + '\Ajena.pas', Crlf('unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
  var Dpr := Dir + '\Fixture.dpr';
  Fuente := TextoUtf8(Dpr);
  Exige(Fuente.Contains('uses'), Copy(Fuente, 1, 200));
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente, 'uses', 'uses'#13#10'  Ajena,', [])));
  // ANTES del primer <Import>: un PropertyGroup detras de los Import no llega a dcc (medido el 21-oct-2026: DCC_UnitSearchPath
  // tras los Import da F2613), y aqui hace falta que llegue
  var Payload := Definidores + '<PropertyGroup><Cfg_1>true</Cfg_1></PropertyGroup>' +
    Grupo('''$(Cfg_1)''!=''''', Format('<DCC_UnitSearchPath>%s</DCC_UnitSearchPath>', [EscapaXml(Fuera)]));
  Exige(Xml.Contains('<Import Project='), '''<Import Project='' in xml');
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(StringReplace(Xml, '<Import Project=', Payload + '<Import Project=', [])));
  R := Build(Proyecto, 'Release');
  Check('G13 msbuild LEE el grupo de la bandera plantada (una unidad solo en FUERA por su search path): BUILD-050',
    Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT) and R.Contains('<DCC_UnitSearchPath>'), Copy(R, 1, 300));
end;

initialization
  Apunta('build_grupos_1215', 'build grupos 1215', TBuildGrupos1215);

end.
