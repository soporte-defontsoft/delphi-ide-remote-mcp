unit Bat.BuildPrefijo1220;

{ Un search path con el prefijo de ruta extendida de Windows (\\?\) hacia FUERA de las
  raices (revisor B de la 1.22.0, medido el 21-oct-2026): la puerta del build (JuzgaTrozo)
  tomaba "un ':' con barras detras" por una URL y no juzgaba el trozo, y dcc SI abre una
  carpeta por ese prefijo: una unidad que solo estaba fuera compilaba. Ahora el prefijo se
  quita antes de juzgar (SinPrefijoDeDispositivo, la casa de Lsp.Rutas) y la ruta pasa por la
  puerta como cualquier otra; una de dentro con prefijo sigue compilando.

  Fixture: un proyecto de consola (delphi_create) cuyo .dpr usa Ajena, una unidad que solo
  esta en FUERA (o en lib\, dentro); el search path va en un grupo base ANTES del primer
  <Import> (tras los Import no llega a dcc).

    X0 control: la carpeta de fuera sin prefijo: BUILD-050 citando DCC_UnitSearchPath (sigue)
    X1 la misma con \\?\ delante: BUILD-050 citando DCC_UnitSearchPath (ROJA contra 1.21.4 y
       contra 0edfeb7: compilaba, con la unidad de fuera)
    X2 \\?\ hacia lib\ de DENTRO: compila (el prefijo no niega lo de dentro)

  De tests\python\test_build_prefijo_1220.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  AJENA = 'unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;

type
  TBuildPrefijo1220 = class(TPrueba)
  strict private
    Proyecto: string;
    Xml: string;
    function Build(const Proyecto: string): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): Boolean;
    function LecturaFuera(const R: string): Boolean;
    procedure ConSearchpath(const Ruta: string);
  public
    procedure Mide; override;
  end;

function TBuildPrefijo1220.Build(const Proyecto: string): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Release'], 600);
end;

function TBuildPrefijo1220.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TBuildPrefijo1220.Detalle(const R: string): Boolean;
begin
  Result := TJson.De(R)['firstError'].Algo or (Copy(R, 1, 400) <> '');
end;

function TBuildPrefijo1220.LecturaFuera(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT) and R.Contains('<DCC_UnitSearchPath>');
end;

procedure TBuildPrefijo1220.ConSearchpath(const Ruta: string);
begin
  var Payload := Format('<PropertyGroup ' +
      'Condition="''$(Base)''!=''''"><DCC_UnitSearchPath>%s</DCC_UnitSearchPath></PropertyGroup>', [EscapaXml(Ruta)]);
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(StringReplace(Xml, '<Import Project=', Payload + '<Import Project=', [])));
end;

procedure TBuildPrefijo1220.Mide;
var
  Fuente: string;
begin
  // fuera de la raiz del servidor, hermana de BASE
  var Fuera := OtraCarpeta('build-prefijo-fuera');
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
  ConSearchpath(Fuera);
  R := Build(Proyecto);
  Check('X0 control: la carpeta de fuera sin prefijo: BUILD-050 (sigue)', LecturaFuera(R), Copy(R, 1, 300));
  ConSearchpath('\\?\' + Fuera);
  R := Build(Proyecto);
  Check('X1 la carpeta de fuera con el prefijo \\?\: BUILD-050 citando DCC_UnitSearchPath', LecturaFuera(R), Copy(R, 1, 300));
  var Lib := Dir + '\lib';
  CreaCarpeta(Lib);
  Escribe(Lib + '\Ajena.pas', Crlf(AJENA));
  ConSearchpath('\\?\' + Lib);
  R := Build(Proyecto);
  Check('X2 el prefijo hacia lib\ de dentro: compila', Compila(R), BoolToStr(Detalle(R), True));
end;

initialization
  Apunta('build_prefijo_1220', 'build prefijo 1220', TBuildPrefijo1220);

end.
