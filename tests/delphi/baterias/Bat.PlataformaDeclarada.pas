unit Bat.PlataformaDeclarada;

{ Se compila como en el IDE: la plataforma por defecto del proyecto, y solo
  una que el proyecto declara activa (David, 6-oct-2026: "si un agente compila
  un proyecto del operador, este debe poder entrar despues al IDE y compilar
  igual sin reconfigurar").

  Medido antes: delphi_build compilaba Linux64 (sdk=) de un FMX que no declara
  Linux64, sin los ajustes de esa plataforma y sin que el IDE la mostrara (el
  GuiProbe de Hermes "perdio" asi una plataforma que nunca tuvo); sin platform=
  compilaba Win32 a fuego aunque el proyecto tuviera Win64 por defecto (los que
  crea delphi_create), y delphi_test Win64 a fuego.

    Q1  sin platform=: la plataforma POR DEFECTO del proyecto (Win64 en uno de
        delphi_create), no Win32
    Q2  una plataforma que no declara (Linux64): BUILD-046 y no se compila nada
    Q3  control: tras add-platform, la misma llamada compila
    Q4  tras remove-platform (desactivada, como en el IDE): BUILD-046 otra vez
    Q5  delphi_test run sin platform=: la del proyecto (uno con Win32 por
        defecto: Win32, no el Win64 de antes)
    Q6  un .dproj sin bloque <Platforms> (anterior a las plataformas): solo su
        plataforma por defecto; Win64 -> BUILD-046

  De tests\python\test_plataforma_declarada.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPlataformaDeclarada = class(TPrueba)
  strict private
    function J(const T: string): TJson;
    procedure PonDefecto(const Dproj: string; const Plat: string);
  public
    procedure Mide; override;
  end;

function TPlataformaDeclarada.J(const T: string): TJson;
begin
  Result := TJson.De(T);
end;

{ El selector <Platform Condition="'$(Platform)'==''">X</Platform>, como lo deja el IDE al cambiar la plataforma activa. }
procedure TPlataformaDeclarada.PonDefecto(const Dproj: string; const Plat: string);
begin
  var T := TextoUtf8(Dproj);
  var T2 := TRegEx.Create('(<Platform Condition=\"''\$\(Platform\)''==''''\">)\w+(</Platform>)').Replace(T,
    Format('${1}%s${2}', [Plat]), 1);
  Exige(T2 <> T, 'sin selector en ' + Dproj);
  Escribe(Dproj, Crlf(T2));
end;

{ Con el sdk de esta maquina, si lo hay. }
function ConSdk(const A: array of const; const ASdk: string): TJSONObject;
begin
  Result := Argumentos(A);
  if ASdk <> '' then
    Anade(Result, ['sdk', ASdk]);
end;

procedure TPlataformaDeclarada.Mide;
begin
  Arranca(['DELPHI_MCP_ALLOW_TESTS=1'], 900);
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'PD', 'dir', Jaula + '\PD']);
  var D := Jaula + '\PD\PD.dproj';
  var Sale := Llama('delphi_build', ['project', D], 900);
  var JLeido := J(Sale);
  // (BUILD-036 esta retirado: su ausencia era cierta por construccion y se quito de aqui; revisor de baterias, 18-oct-2026)
  Check('Q1 sin platform=: la por defecto del proyecto (Win64), no Win32', JLeido['success'].Si and
    (JLeido['platform'].Txt = 'Win64') and JLeido['output'].Txt.Contains('\Win64\'), Copy(Sale, 1, 300));
  // el SDK de Linux64 que el IDE de ESTA maquina tiene por defecto (delphi_paserver profiles), no zorin18 a mano. Sin ninguno
  // Linux64 no se compila aqui: Q3 no se mide (Q2 y Q4 si: la negativa va antes de mirar ningun SDK)
  var SDK := SdkPorDefecto(Srv, 'Linux64');
  Sale := Llama('delphi_build', ConSdk(['project', D, 'platform', 'Linux64'], SDK), 900);
  Check('Q2 Linux64 sin declarar: BUILD-046 y no se compila nada', Es(Sale, SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT) and
    not TDirectory.Exists(Jaula + '\PD\Linux64'), Copy(Sale, 1, 300));
  var R := Llama('delphi_config', ConSdk(['command', 'add-platform', 'platform', 'Linux64', 'project', D], SDK));
  if SDK <> '' then
  begin
    Sale := Llama('delphi_build', ['project', D, 'platform', 'Linux64'], 900);
    JLeido := J(Sale);
    Check(Format('Q3 control: declarada con add-platform (sdk=%s), compila', [SDK]), JLeido['success'].Si, Copy(R, 1, 120) +
      ' | ' + Copy(Sale, 1, 300));
  end
  else
    Writeln('NOTA: Q3 no se mide: el IDE de esta maquina no tiene SDK por defecto para Linux64');
  Llama('delphi_config', ['command', 'remove-platform', 'platform', 'Linux64', 'project', D]);
  Sale := Llama('delphi_build', ['project', D, 'platform', 'Linux64'], 900);
  Check('Q4 desactivada con remove-platform: BUILD-046', Es(Sale, SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT), Copy(Sale, 1, 300));
  Llama('delphi_create', ['kind', 'project-test', 'name', 'PT', 'dir', Jaula + '\PT']);
  var T_2 := Jaula + '\PT\PT.dproj';
  PonDefecto(T_2, 'Win32');
  Sale := Llama('delphi_test', ['command', 'run', 'project', T_2], 900);
  JLeido := J(Sale);
  Check('Q5 delphi_test sin platform=: la del proyecto (Win32), no el Win64 de antes', JLeido['platform'].Txt = 'Win32',
    Copy(Sale, 1, 300));
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PV', 'dir', Jaula + '\PV']);
  var V := Jaula + '\PV\PV.dproj';
  var T := TextoUtf8(V);
  T := TRegEx.Create('\s*<Platforms>.*?</Platforms>', [roSingleLine]).Replace(T, '', 1);
  Exige(not T.Contains('<Platforms>'), '''<Platforms>'' not in t');
  Escribe(V, Crlf(T));
  var Defecto := TRegEx.Match(T, '<Platform Condition=\"''\$\(Platform\)''==''''\">(\w+)</Platform>').Groups[1].Value;
  var Otra := IfThen((Defecto = 'Win64'), 'Win32', 'Win64');
  Sale := Llama('delphi_build', ['project', V, 'platform', Otra], 900);
  Check('Q6 .dproj sin <Platforms>: solo su plataforma por defecto, otra -> BUILD-046',
    Es(Sale, SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT), Copy(Sale, 1, 300));
  // el control: la por defecto SI compila; sin el, un lector que no diera ninguna activa (Activas nil) dejaba Q6 verde
  // negandolas todas (revisor de baterias de la 1.27)
  Sale := Llama('delphi_build', ['project', V, 'platform', Defecto], 900);
  Check('Q6 control: ...y su plataforma por defecto compila', J(Sale)['success'].Si, Copy(Sale, 1, 300));
  // sys.exit: la carpeta se borra en el finally
end;

initialization
  Apunta('plataforma_declarada', 'plataforma declarada battery', TPlataformaDeclarada);

end.
