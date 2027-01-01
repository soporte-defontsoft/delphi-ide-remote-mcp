unit Bat.ConfigPaisaje1231;

{ delphi_config y delphi_create: cinco reglas que vivian en dos sitios con dos respuestas (V203, V205,
  V206, V213 y V214 de la 1.23.1, revisor del paisaje del 29-oct).

    K1 set-sdk sdk=ZORIN18: el .dproj lleva el nombre de la LISTA del IDE (zorin18.sdk), no la grafia
       tecleada; el build ya elegia el de la lista y set-sdk escribia el del agente (V203; ROJA contra
       283f3f2). Sin zorin18.sdk registrado en esta maquina no se mide (NOTA)
    K2 add-searchpath platform=Win64 path=lib\$(Platform): se acepta (la puerta expandia solo los macros
       del IDE: CFG-017 "unknown macro" de un search path que el build expande; V205, ROJA)
    K3 add-searchpath path=$(MSBuildProjectDirectory)\comun: se acepta (las reservadas de msbuild, las que
       ya leian los ajustes del motor; V205, ROJA)
    K4 remove-searchpath de una entrada con una letra no ASCII pedida en otra caja (A-ene-O / a-ene-o): se quita,
       como add-searchpath ya la daba por listada (SameText solo junta A..Z; V206, ROJA)
    K5 el .gitignore de un proyecto nuevo ignora la salida de las 13 plataformas (nombraba 6: V213, ROJA)
    K6 create kind=datamodule en un proyecto FMX cuyo .dproj no trae FrameworkType: el modulo es de FMX,
       por EL juez del marco (el del form; V214, ROJA: Vcl.Controls.TControl)

  De tests\python\test_config_paisaje_1231.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TConfigPaisaje1231 = class(TPrueba)
  strict private
    function Config(const Proyecto: string; const Comando: string; const Campos: array of const): string;
    function LeeUno(const Ruta: string): string;
  public
    procedure Mide; override;
  end;

function TConfigPaisaje1231.Config(const Proyecto: string; const Comando: string; const Campos: array of const): string;
begin
  var Args := Obj(['project', Proyecto, 'command', Comando]);
  Anade(Args, Campos);
  Result := Llama('delphi_config', Args);
end;

function TConfigPaisaje1231.LeeUno(const Ruta: string): string;
begin
  Exit(TextoUtf8(Ruta));
end;

procedure TConfigPaisaje1231.Mide;
var
  R: string;
  X: string;
begin
  Arranca([], 300);
  var D := Jaula + '\cons';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Cons', 'dir', D]);
  var Dproj := D + '\Cons.dproj';
  // un SDK de Linux64 que el IDE de ESTA maquina tiene registrado: su SDK por defecto, como lo dice el servidor
  // (delphi_paserver profiles); era zorin18 a mano (revisor de baterias de la 1.27: la version ya salia de delphi_installs)
  var SDK := SdkPorDefecto(Srv, 'Linux64');
  if (SDK <> '') and (SDK.ToUpper <> SDK) then
  begin
    Config(Dproj, 'add-platform', ['platform', 'Linux64']);
    R := Config(Dproj, 'set-sdk', ['platform', 'Linux64', 'sdk', SDK.ToUpper]);
    X := LeeUno(Dproj);
    Check(Format('K1 set-sdk sdk=%s: el .dproj lleva el nombre de la lista del IDE (%s.sdk)', [SDK.ToUpper, SDK]),
      X.Contains(Format('<PlatformSDK>%s.sdk</PlatformSDK>', [SDK])),
      Dice([Copy(R, 1, 200), Junta(Todas(X, '<PlatformSDK>[^<]*<'))]));
  end
  else
    Writeln(Format('NOTA: K1 no se mide: el IDE de esta maquina no tiene un SDK de Linux64 por defecto con minusculas ' +
        'en su nombre (''%s'')', [SDK]));
  CreaCarpeta(D + '\lib\Win64');
  R := Config(Dproj, 'add-searchpath', ['platform', 'Win64', 'path', 'lib\$(Platform)']);
  // (revisor de baterias de la 1.27) K2-K4: `not mc.rechazado` dejaba pasar un INTERNAL o un timeout; aceptado es su CFG de
  // exito (SN_CONFIG_PATH_ADDED_FMT / _REMOVED_FMT)
  Check('K2 add-searchpath platform=Win64 path=lib\$(Platform): aceptado', Abre(R, SN_CONFIG_PATH_ADDED_FMT) and
    LeeUno(Dproj).Contains('lib\$(Platform)'), Copy(R, 1, 300));
  CreaCarpeta(D + '\comun');
  R := Config(Dproj, 'add-searchpath', ['path', '$(MSBuildProjectDirectory)\comun']);
  Check('K3 add-searchpath path=$(MSBuildProjectDirectory)\comun: aceptado', Abre(R, SN_CONFIG_PATH_ADDED_FMT) and
    LeeUno(Dproj).Contains('$(MSBuildProjectDirectory)\comun'), Copy(R, 1, 300));
  var ANO := 'A' + #209 + 'O';
  var AnoLeido := 'a' + #241 + 'o';
  CreaCarpeta(D + '\' + ANO);
  // (revisor de baterias de la 1.27) el montaje con su control: si el add no escribia A-ENE-O, "no esta tras el remove" pasaba
  // sin quitar nada (y la NOTA de "no estaba", CFG-022, no es un rechazo)
  var Ra := Config(Dproj, 'add-searchpath', ['path', ANO]);
  Check('K4 fixture: add-searchpath escribe A-ENE-O', Abre(Ra, SN_CONFIG_PATH_ADDED_FMT) and LeeUno(Dproj).Contains(ANO),
    Copy(Ra, 1, 300));
  R := Config(Dproj, 'remove-searchpath', ['path', AnoLeido]);
  Check('K4 remove-searchpath a-ene-o de la entrada A-ENE-O: se quita (como add-searchpath la daba por listada)',
    Abre(R, SN_CONFIG_PATH_REMOVED_FMT) and not LeeUno(Dproj).Contains(ANO), Copy(R, 1, 300));
  // (revisor de baterias de la 1.27) las plataformas, las que el servidor conoce (su BUILD-003 las lista, la misma
  // PlataformasConocidas de Lsp.Dproj), no 7 de las 13 a mano
  var Rp := Config(Dproj, 'add-platform', ['platform', 'NoEsPlataforma']);
  var P := TrozosDeFormato(SR_PLATAFORMA_NO_VALIDA_FMT);
  var LasDos: TArray<string>;
  if Abre(Rp, SR_PLATAFORMA_NO_VALIDA_FMT) and Rp.Contains(P[1]) and Rp.Contains(P[2]) then
    LasDos := Cada((EnDos(EnDos(Rp, P[1])[1], P[2])[0]).Split([',']), function(PLeido: string): string
begin
  Result := PLeido.Trim;
end)
  else
    LasDos := nil;
  var Gi := LeeUno(D + '\.gitignore');
  var Faltan := LosQue(LasDos, function(const PLeido: string): Boolean
begin
  Result := not MatchStr(PLeido + '/', Lineas(Gi));
end);
  Check('K5 el .gitignore de un proyecto nuevo ignora la salida de todas las plataformas', (Length(LasDos) > 1) and
    (Faltan = nil), Dice([Junta(Faltan), Copy(Rp, 1, 300)]));
  var F := Jaula + '\fmx';
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Fx', 'dir', F]);
  var Fdproj := F + '\Fx.dproj';
  X := LeeUno(Fdproj);
  Escribe(Fdproj, TRegEx.Replace(X, '\s*<FrameworkType>[^<]*</FrameworkType>', ''));
  R := Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatos', 'project', F + '\Fx.dpr']);
  var Pas := F + '\UDatos.pas';
  Check('K6 datamodule en un FMX sin FrameworkType en su .dproj: el modulo es de FMX', Existe(Pas) and
    LeeUno(Pas).Contains('FMX.Controls.TControl'), Copy(R, 1, 300));
end;

initialization
  Apunta('config_paisaje_1231', 'delphi_config y delphi_create: reglas en dos sitios 1231 (V203, V205, V206, V213, V214)',
    TConfigPaisaje1231);

end.
