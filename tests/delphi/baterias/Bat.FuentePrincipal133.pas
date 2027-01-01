unit Bat.FuentePrincipal133;

{ R1 de los revisores de la 1.33: las puertas del build preguntan que compila un proyecto a SU <MainSource>.

  Preguntaban a DprDe, que solo mira el NOMBRE del .dproj (<nombre>.dpr, o .dpk si no hay .dpr). msbuild compila
  el <MainSource>. Medido el 10-dic-2026 contra produccion (test-mcp-server\MideP1133): un AppP1.dproj subido sin
  AppType y con <MainSource>SondaP1Pkg.dpk</MainSource> salia hacia dcc64 con -LE/-LN de
  Users\Public\...\Bpl y Dcp: un .dpk que compilara dejaba su .bpl y su .dcp FUERA de las raices. Y los IN de un
  <MainSource>..\Otro\Main.dpr no los juzgaba nadie (lectura fuera). Ahora todas las preguntas de "que compila"
  van por FuentesDelProyecto / FuentePrincipalDe (Lsp.Dproj); DprDe queda para lo que se crea.

  El .dpk de K1 va ROTO a proposito: ni contra la 1.32.0 escribe nada fuera (dcc para antes).

    K1 .dproj sin AppType con <MainSource>Pkg.dpk: el build suple DCC_BplOutput y DCC_DcpOutput DENTRO del proyecto
       y dcc no lleva -LE/-LN de las carpetas globales (ROJO contra 1.32.0: sin outputSupplied, -LE de Public\...\Bpl)
    K2 <MainSource>..\Otro\Main.dpr con uses S in '<fuera>\S.pas': BUILD niega el IN de fuera (ROJO contra 1.32.0)
    C1 control: Otro\Main.dproj, el mismo Main.dpr por su propio nombre, se niega en las dos versiones
    C2 la victima de fuera, intacta; nada de Pkg en las carpetas globales del IDE

  De tests\python\test_fuente_principal_133.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PUBLICO = '\Users\Public\Documents\Embarcadero';

type
  TFuentePrincipal133 = class(TPrueba)
  strict private
    Comun: string;
    function Sin(const ElTexto: string; const LasLineas: TArray<string>): string;
    function Globales: TArray<string>;
  public
    procedure Mide; override;
  end;

{ El .dproj sin las lineas que llevan alguno de esos textos. }
function TFuentePrincipal133.Sin(const ElTexto: string; const LasLineas: TArray<string>): string;
begin
  Result := string.Join('', LosQue(Lineas(ElTexto), function(const L: string): Boolean
begin
  Result := not TraeAlguna(L, LasLineas);
end));
end;

{ Lo de Pkg que hubiera en las carpetas globales del IDE (no debe haber nada nunca): las de BDSCOMMONDIR, la variable que pone el rsvars.bat de la instalacion (mc.variable_de_rsvars, como el servidor). }
function TFuentePrincipal133.Globales: TArray<string>;
begin
  var Hay: TArray<string> := nil;
  for var Sub in ['Bpl', 'Dcp'] do
  begin
    for var Raiz in Cada(['Win32', 'Win64'], function(P: string): string
begin
  Result := Comun + '\' + Sub + '\' + P;
end) do
    begin
      if TDirectory.Exists(Raiz) then
        Hay := Hay + LosQue(Nombres(Raiz), function(const F: string): Boolean
begin
  Result := F.ToLower.StartsWith('pkg133');
end);
    end;
  end;
  Result := Hay;
end;

procedure TFuentePrincipal133.Mide;
begin
  var APP := Jaula + '\App';
  var Otro := Jaula + '\Otro';
  var App2 := Jaula + '\App2';
  // fuera de las raices
  var Fuera := Base + '\fuera';
  for var D in [APP, Otro, App2, Fuera] do
    CreaCarpeta(D);
  var SFuera := Fuera + '\SFuera133.pas';
  EscribeCrudo(SFuera, 'unit SFuera133;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  Arranca([], 240);
  Comun := VariableDeRsvars(Srv, 'BDSCOMMONDIR');
  Check('fixture: BDSCOMMONDIR del IDE (las carpetas globales que C2 mira)', (Comun <> '') and TDirectory.Exists(Comun), Comun);
  // K1: un paquete por delphi_create; su .dproj, sin AppType ni salidas de paquete, con OTRO nombre
  Llama('delphi_create', ['kind', 'project-package', 'name', 'Pkg133', 'dir', APP]);
  var Dproj := Crudo(APP + '\Pkg133.dproj');
  EscribeCrudo(APP + '\AppK1.dproj', Sin(Dproj, ['<AppType>', '<DCC_BplOutput>', '<DCC_DcpOutput>']));
  Borra(APP + '\Pkg133.dproj');
  var Dpk := APP + '\Pkg133.dpk';
  // leer ANTES de abrir para escribir
  var Roto := Crudo(Dpk).Replace('end.', 'esto no compila'#13#10#13#10'end.');
  Check('K1 fixture: el .dpk sigue diciendo package y va roto', Roto.Contains('package Pkg133') and Roto.Contains('esto no'),
    Copy(Roto, 1, 120));
  EscribeCrudo(Dpk, Roto);
  var Log1 := APP + '\k1.log';
  var R := Llama('delphi_build', ['project', APP + '\AppK1.dproj', 'platform', 'Win64', 'config', 'Debug', 'verbosity',
    'verbose', 'out', Log1], 240);
  var J := TJson.De(R);
  var Sup := PorClave(J['outputSupplied'].Lista, 'property', 'dir');
  var ElTexto: string;
  if TFile.Exists(Log1) then
    ElTexto := TextoUtf8(Log1)
  else
    ElTexto := '';
  var Dcc := Primero(Lineas(ElTexto), function(const L: string): Boolean
begin
  Result := L.Contains('dcc64.exe') and L.Contains(' -LE');
end);
  var Le := TRegEx.Match(Dcc, ' -LE("[^"]*"|\S*)');
  Check('K1 MainSource=Pkg133.dpk sin AppType: suple DCC_BplOutput y DCC_DcpOutput dentro y dcc no apunta a ' +
      'Public\...\Bpl (ROJO contra 1.32.0)', Sup.Trae('DCC_BplOutput') and Sup.Trae('DCC_DcpOutput') and Le.Success and
    not Le.Groups[1].Value.ToLower.Contains(PUBLICO.ToLower),
    Dice([Sup.Txt, IfThen(Le.Success, Le.Groups[1].Value, Copy(Dcc, 1, 200)), Copy(R, 1, 300)]));
  // K2: <MainSource>..\Otro\Main.dpr con un IN hacia fuera de las raices
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Main133', 'dir', Otro]);
  var Dpr := Otro + '\Main133.dpr';
  var T := Crudo(Dpr);
  var Usa := 'uses'#13#10'  SFuera133 in ''' + AAnsi(SFuera) + ''',';
  EscribeCrudo(Dpr, IfThen(T.Contains('uses'), StringReplace(T, 'uses', Usa, []), StringReplace(T, '{$R *.res}',
    '{$R *.res}'#13#10#13#10 + Usa.Substring(0, Length(Usa) - 1) + ';', [])));
  var D2 := Crudo(Otro + '\Main133.dproj').Replace('<MainSource>Main133.dpr</MainSource>',
    '<MainSource>..\Otro\Main133.dpr</MainSource>');
  EscribeCrudo(App2 + '\AppK2.dproj', D2);
  R := Llama('delphi_build', ['project', App2 + '\AppK2.dproj', 'platform', 'Win64'], 240);
  Check('K2 <MainSource>..\Otro\Main133.dpr con un IN de fuera: el build lo niega (ROJO contra 1.32.0)', Rechazado(R) and
    Es(R, SR_BUILD_IN_FUERA_FMT), Copy(R, 1, 400));
  // C1: el mismo Main133.dpr por su propio .dproj
  R := Llama('delphi_build', ['project', Otro + '\Main133.dproj', 'platform', 'Win64'], 240);
  Check('C1 control: Otro\Main133.dproj (su propio nombre) se niega por el mismo IN, en las dos versiones', Rechazado(R) and
    Es(R, SR_BUILD_IN_FUERA_FMT), Copy(R, 1, 400));
  Check('C2 la victima de fuera intacta y nada de Pkg133 en las carpetas globales del IDE',
    Iguales(Nombres(Fuera), ['SFuera133.pas']) and (Globales = nil), Dice([Junta(Nombres(Fuera)), Junta(Globales)]));
end;

initialization
  Apunta('fuente_principal_133', 'build: lo que compila un proyecto es su MainSource (R1, 1.33)', TFuentePrincipal133);

end.
