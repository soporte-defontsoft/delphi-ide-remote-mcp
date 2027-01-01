unit Bat.BuildEvaluador1220;

{ La puerta del build evalua las Condition de los grupos del .dproj como msbuild, y lo que
  decia que era de OTRO build no se juzgaba. El revisor E de la 1.22.0 (medido el 21-oct-2026 con
  el msbuild 4.8 del IDE) encontro cinco formas en que el evaluador decia "falso" donde msbuild
  aplica el grupo, y un search path hacia FUERA en ese grupo compilaba con una unidad de fuera:

    X0 control: el search path de fuera en un grupo base: BUILD-050 (sigue)
    X1 un PropertyGroup dentro de ProjectExtensions (msbuild lo ignora) ponia a 0 la bandera que
       abre el grupo: BUILD-050 (ROJA contra 2860249: compilaba con la unidad de fuera)
    X2 ...dentro de un <Target> que nadie ejecuta: negado (roja igual; desde la 1.39, BUILD-017)
    X3 un valor se fija EXPANDIDO al definirlo (<Tarde>$(Antes)</Tarde> vale lo que Antes valia
       entonces, no despues): Tarde vale a, el grupo se aplica: BUILD-050 (roja: compilaba)
    X4 una global del build (/p:PreBuildEvent=, vaciado) gana a lo que el .dproj pone, aun
       definido antes: BUILD-050 (roja)
    X5 msbuild compara '1.0'=='1' como numeros y desescapa '%31': BUILD-050 (roja)
    X6 control: la forma de X3 con Antes definida UNA vez (Tarde vale a, el grupo se aplica) hacia
       lib\ de DENTRO: compila (no se niega de mas)

  Fixture como test_build_prefijo_1220: un proyecto de consola cuyo .dpr usa Ajena, una unidad que
  solo esta en FUERA (o en lib\); los grupos van ANTES del primer <Import>, y en X1 el
  ProjectExtensions del IDE se mueve delante (msbuild solo admite uno, en cualquier sitio: MSB4079
  con dos, medido).

  De tests\python\test_build_evaluador_1220.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  AJENA = 'unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  PEREZOSA = '<PropertyGroup><Antes>a</Antes><Tarde>$(Antes)</Tarde><Antes>b</Antes></PropertyGroup>';

type
  TBuildEvaluador1220 = class(TPrueba)
  strict private
    Proyecto: string;
    SinExtensiones: string;
    Xml: string;
    function Build(const Proyecto: string): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): string;
    function LecturaFuera(const R: string): Boolean;
    function Grupo(const Ruta: string; const Condicion: string = ''): string;
    procedure Con(const Payload: string; ExtensionesDelante: Boolean = False);
  public
    procedure Mide; override;
  end;

function TBuildEvaluador1220.Build(const Proyecto: string): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Release'], 600);
end;

function TBuildEvaluador1220.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TBuildEvaluador1220.Detalle(const R: string): string;
begin
  Result := IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(R, 1, 400));
end;

function TBuildEvaluador1220.LecturaFuera(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT) and R.Contains('<DCC_UnitSearchPath>');
end;

function TBuildEvaluador1220.Grupo(const Ruta: string; const Condicion: string = ''): string;
begin
  var Cond := IfThen((Condicion <> ''), Format(' Condition="%s"', [Condicion]), '');
  Result := Format('<PropertyGroup%s><DCC_UnitSearchPath>%s</DCC_UnitSearchPath></PropertyGroup>', [Cond, EscapaXml(Ruta)]);
end;

procedure TBuildEvaluador1220.Con(const Payload: string; ExtensionesDelante: Boolean = False);
begin
  var LaBase := IfThen(ExtensionesDelante, SinExtensiones, Xml);
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(StringReplace(LaBase, '<Import Project=', Payload + '<Import Project=', [])));
end;

procedure TBuildEvaluador1220.Mide;
var
  Fuente: string;
begin
  // fuera de la raiz del servidor, hermana de BASE
  var Fuera := OtraCarpeta('build-evaluador-fuera');
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var Dir := Base + '\fixture';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Proyecto := Dir + '\Fixture.dproj';
  Escribe(Fuera + '\Ajena.pas', Crlf(AJENA));
  var Dpr := Dir + '\Fixture.dpr';
  Fuente := TextoUtf8(Dpr);
  Exige(Fuente.Contains('uses'), Copy(Fuente, 1, 200));
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente, 'uses', 'uses'#13#10'  Ajena,', [])));
  Xml := TextoUtf8(Proyecto);
  Exige(Xml.Contains('<Import Project='), '''<Import Project='' in xml');
  var M := TRegEx.Match(Xml, '<ProjectExtensions>.*?</ProjectExtensions>', [roSingleLine]);
  Exige(M.Success, 'el .dproj del IDE trae ProjectExtensions');
  var Extensiones := M.Value;
  SinExtensiones := StringReplace(Xml, Extensiones, '', []);
  Con(Grupo(Fuera, '''$(Base)''!='''''));
  R := Build(Proyecto);
  Check('X0 control: el search path de fuera en un grupo base: BUILD-050 (sigue)', LecturaFuera(R), Copy(R, 1, 300));
  // el ProjectExtensions del IDE, movido delante y con un PropertyGroup plantado dentro
  var Plantado := StringReplace(Extensiones, '<ProjectExtensions>',
    '<ProjectExtensions><PropertyGroup><Puerta>0</Puerta></PropertyGroup>', []);
  Con('<PropertyGroup><Puerta>1</Puerta></PropertyGroup>' + Plantado + Grupo(Fuera, '''$(Puerta)''==''1'''), True);
  R := Build(Proyecto);
  Check('X1 la bandera a 0 dentro de ProjectExtensions (msbuild lo ignora): BUILD-050', LecturaFuera(R), Copy(R, 1, 300));
  Con('<PropertyGroup><Puerta>1</Puerta></PropertyGroup><Target ' +
      'Name="Nada"><PropertyGroup><Puerta>0</Puerta></PropertyGroup></Target>' + Grupo(Fuera, '''$(Puerta)''==''1'''));
  R := Build(Proyecto);
  // (desde la 1.39 una propiedad dentro de un <Target> no entra: BUILD-017, antes de evaluar nada)
  Check('X2 la bandera a 0 dentro de un Target que nadie ejecuta: negado', Rechazado(R) and Es(R, SR_BUILD_HAZARD_FMT) and
    TRegEx.Match(R, PatronDeFormato(SF_CFG_HAZARD_VALOR_EN_TARGET_FMT)).Success, Copy(R, 1, 300));
  Con(PEREZOSA + Grupo(Fuera, '''$(Tarde)''==''a'''));
  R := Build(Proyecto);
  Check('X3 un valor se fija expandido al definirlo (Antes dos veces): Tarde vale a y el grupo se aplica: BUILD-050',
    LecturaFuera(R), Copy(R, 1, 300));
  Con('<PropertyGroup><PreBuildEvent>echo x</PreBuildEvent></PropertyGroup>' + Grupo(Fuera, '''$(PreBuildEvent)''=='''''));
  R := Build(Proyecto);
  Check('X4 la global del build (/p:PreBuildEvent= vaciado) gana al .dproj: BUILD-050', LecturaFuera(R), Copy(R, 1, 300));
  Con('<PropertyGroup><Puerta>1.0</Puerta><Esc>%31</Esc></PropertyGroup>' +
    Grupo(Fuera, '''$(Puerta)''==''1'' and ''$(Esc)''==''1'''));
  R := Build(Proyecto);
  Check('X5 numeros (1.0 es 1) y escapes (%31 es 1) como msbuild: BUILD-050', LecturaFuera(R), Copy(R, 1, 300));
  var Lib := Dir + '\lib';
  CreaCarpeta(Lib);
  Escribe(Lib + '\Ajena.pas', Crlf(AJENA));
  Con('<PropertyGroup><Antes>a</Antes><Tarde>$(Antes)</Tarde></PropertyGroup>' + Grupo(Lib, '''$(Tarde)''==''a'''));
  R := Build(Proyecto);
  Check('X6 control: Antes una vez, Tarde vale a y el grupo se aplica hacia lib\ de dentro: compila', Compila(R), Detalle(R));
end;

initialization
  Apunta('build_evaluador_1220', 'build evaluador 1220', TBuildEvaluador1220);

end.
