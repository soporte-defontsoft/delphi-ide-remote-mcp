unit Bat.BuildComodin129;

{ 1.29 (I8-4 de la 1.21.2): un trozo con comodin (* o ?) de lo que lee el build se negaba, pero como BUILD-050
  "OUTSIDE what a build here may read", aunque la carpeta fuera del proyecto: la puerta lo negaba por su anomalia
  (GUARD-024) y el mensaje contaba otra cosa. msbuild expande un comodin de un Include a ficheros que nadie nombro,
  y lo que lee el build se juzga fichero a fichero: se niega con su propio codigo, BUILD-071, que lo dice.

    W1 <DCCReference Include="sub\*.pas"/> dentro del proyecto -> BUILD-071 (comodin). ROJO contra 1a549076: BUILD-050
    W2 control: una DCCReference de fuera de la jaula sigue siendo BUILD-050

  De tests\python\test_build_comodin_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBuildComodin129 = class(TPrueba)
  strict private
    procedure ConReferencia(const Dproj: string; const Include: string);
  public
    procedure Mide; override;
  end;

procedure TBuildComodin129.ConReferencia(const Dproj: string; const Include: string);
begin
  var T := TalCual(Dproj);
  var Ancla := '<DelphiCompile Include="$(MainSource)">';
  Exige(T.Contains(Ancla), Dproj);
  T := StringReplace(T, Ancla, Format('<DCCReference Include="%s"/>'#13#10'        %s', [Include, Ancla]), []);
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(T));
end;

procedure TBuildComodin129.Mide;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  Arranca([], 300);
  var P := Jaula + '\Com';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Com', 'dir', P]);
  CreaCarpeta(P + '\sub');
  EscribeDos(P + '\sub\UA.pas', 'unit UA;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  var Dproj_2 := P + '\Com.dproj';
  ConReferencia(Dproj_2, 'sub\*.pas');
  var R := Llama('delphi_build', ['project', Dproj_2, 'platform', 'Win64'], 300);
  Check('W1 una DCCReference con comodin dentro del proyecto: BUILD-071, no "OUTSIDE". ROJO contra 1a549076',
    Abre(R, SR_BUILD_LECTURA_COMODIN_FMT) and not Abre(R, SR_BUILD_LECTURA_FUERA_FMT), Copy(R, 1, 300));
  var P2 := Jaula + '\Fue';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Fue', 'dir', P2]);
  EscribeDos(Fuera + '\UF.pas', 'unit UF;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  var Dproj2 := P2 + '\Fue.dproj';
  ConReferencia(Dproj2, Fuera + '\UF.pas');
  R := Llama('delphi_build', ['project', Dproj2, 'platform', 'Win64'], 300);
  Check('W2 control: una DCCReference de fuera sigue siendo BUILD-050', Abre(R, SR_BUILD_LECTURA_FUERA_FMT), Copy(R, 1, 300));
end;

initialization
  Apunta('build_comodin_129', 'un comodin en lo que lee el build (1.29)', TBuildComodin129);

end.
