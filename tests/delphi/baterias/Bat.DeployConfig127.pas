unit Bat.DeployConfig127;

{ C de la 1.27: lo que el proyecto despliega con otra configuracion, y el manifiesto que se genera en Linux.

  Medido el 3-nov-2026 contra el Zorin, como agente: add-deployfile de un fichero de datos sin config= lo
  anade a la configuracion activa (Debug), como el Deployment Manager del IDE, que anade a una sola; un
  Deploy de Release despues no lo llevo y la respuesta no decia nada (la app enseno "SIN DATOS"). Y
  BUILD-005 decia que una app GUI necesita el manifiesto rico del IDE: para Linux64 el IDE escribe el
  mismo, el binario (el .deployproj de un FMX suyo), y una FMX corrio con el.

  Un perfil falso con el paclient de verdad: msbuild compila, llega al Deploy y falla. El aviso es de lo
  que despliega esa configuracion, no de como acabo, asi que va tambien con un Deploy que falla; el camino
  bueno se midio en vivo. Ese paclient no lee el APPDATA de la bateria y va a localhost:64211 (medido el
  18-dic-2026, W26 de la 1.35): Datos llega a el solo tras medir que ahi no escucha nadie
  (mc.paclient_del_ide_sin_destino: D8 mide su E0003); Solo y SinCfg no compilan (mc.no_compila: miden el
  manifiesto y la nota, que el servidor hace antes de msbuild).

    D1 add-deployfile sin config= dice que es solo de esa configuracion
    D2 un Deploy de Release con el fichero solo en Debug lo dice (deployNotThisConfig), y falla en msbuild
    D3 un Deploy de Debug no dice nada
    D4 con el fichero tambien en Release, nada
    D5 el manifiesto que se genera en Linux dice lo medido (BUILD-067), no BUILD-005
    D6 (revisor del paisaje de la 1.27) un proyecto SIN configuraciones declaradas, desplegado en Debug y luego en
       Prod: el manifiesto gana el binario de Prod (ROJA: EnsurePlatformOutputEntries salia con CUALQUIER
       ProjectOutput de la plataforma, y el Deploy de Prod no enviaba el binario)
    D7 la salida de Debug con una Condition propia que no se sabe leer (Exists(...)) no es "de todas": el
       Deploy de Debug le pone la suya (ROJA sin ConfigIlegible en EnsurePlatformOutputEntries, que salia sin
       anadir nada; el arreglo no tenia un check que cayera sin el: revisor de baterias de la 1.27)
    D8 (1.29.3, D36) el E0003 de la conexion que falla: cada error una vez en errors[] y sin BUILD-074 (ROJA: tiene la
       forma de un mensaje de dcc y MensajesSinClasificar lo tomaba por uno cortado, aunque msbuild lo clasifico)

  De tests\python\test_deploy_config_127.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDeployConfig127 = class(TPrueba)
  strict private
    Perfil: string;
    procedure Deploy(out ASale1: string; out ASale2: TJson; const Proyecto: string; const Config: string);
    function SalidasDelManifiesto(const ElTexto: string; const Plataforma: string): TArray<string>;
  public
    procedure Mide; override;
  end;

procedure TDeployConfig127.Deploy(out ASale1: string; out ASale2: TJson; const Proyecto: string; const Config: string);
begin
  var T := Llama('delphi_build', ['project', Proyecto, 'platform', 'Linux64', 'config', Config, 'target', 'Deploy', 'profile',
    Perfil], 600);
  ASale1 := T;
  ASale2 := TJson.De(T);
end;

{ Las DeployFile de clase ProjectOutput del grupo de esa plataforma de un .deployproj, como (Condition, Include): la Condition de la entrada, o la de su grupo si no lleva. }
function TDeployConfig127.SalidasDelManifiesto(const ElTexto: string; const Plataforma: string): TArray<string>;
begin
  Result := LosQue(NodosXml(ElTexto,
    '//*[local-name()="ItemGroup"]/*[local-name()="DeployFile"][normalize-space(*[local-name()="DeployClass"])="ProjectOutput"]',
    function(E: Variant): string
begin
  var DelGrupo := AtributoXml(E.parentNode, 'Condition');
  if not DelGrupo.Contains(Format('''$(Platform)''==''%s''', [Plataforma])) then
    Exit('');
  var Suya := AtributoXml(E, 'Condition');
  Result := (if Suya <> '' then Suya else DelGrupo).Trim + '|' + AtributoXml(E, 'Include');
end), function(const X: string): Boolean
begin
  Result := X <> '';
end);
end;


procedure TDeployConfig127.Mide;
var
  Man2Leido: string;
  Man2b: string;
  Man3: string;
  T3: string;
begin
  Perfil := Format('mcp-c127-%d', [Integer(GetCurrentProcessId)]);
  var Appd := AppdataPerfil(Base, Perfil, '192.0.2.1', 'Linux64');
  var Host := '192.0.2.1';
  var P1 := Jaula + '\Datos\Datos.dproj';
  var P2 := Jaula + '\Solo\Solo.dproj';
  var P3 := Jaula + '\SinCfg\SinCfg.dproj';
  Arranca(['APPDATA=' + Appd, 'DELPHI_MCP_REMOTE_HOSTS=' + Host, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS=' + string.Join(';', [P1, P2, P3])], 600);
  for var P in [P1, P2, P3] do
  begin
    Llama('delphi_create', ['kind', 'project-console', 'dir', ExtractFileDir(P), 'name',
      ChangeFileExt(ExtractFileName(P), '')]);
    Llama('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project', P]);
  end;
  NoCompila(P2);
  NoCompila(P3);
  if not PaclientDelIdeSinDestino(P1, 'D8 mide el E0003 del paclient real') then
    NoCompila(P1);
  Escribe(Jaula + '\Datos\datos.txt', Crlf('datos'#10));
  var T := Llama('delphi_config', ['command', 'add-deployfile', 'platform', 'Linux64', 'path', 'datos.txt', 'project', P1]);
  // ", configuration %s only" de su formato, con la configuracion que toma (Debug)
  var SoloDebug := TrozoDeFormato(SN_CONFIG_DEPLOY_ADDED_FMT, 1, ['Debug']);
  Check('D1 add-deployfile sin config= dice que es solo de esa configuracion', Abre(T, SN_CONFIG_DEPLOY_ADDED_FMT) and
    T.Contains(SoloDebug), Dice([SoloDebug, Copy(T, 1, 400)]));
  var R: TJson;
  Deploy(T, R, P1, 'Release');
  // y falla en msbuild, no antes: una puerta que lo negara antes no compondria la respuesta del build
  Check('D2 fixture: el Deploy llega a msbuild y falla alli', R['success'].No and R['errors'].Algo, Copy(T, 1, 600));
  var Nota := R['deployNotThisConfig'];
  Check('D2 un Deploy de Release dice que datos.txt solo va en Debug', Es(Nota.Txt, SN_BUILD_DEPLOY_OTRAS_CONFIGS_FMT) and
    Nota.Trae('datos.txt (Debug)') and Nota.Trae('config=Release'), Copy(T, 1, 900));
  Check('D2 el binario de Debug no cuenta: va al mismo sitio que el de Release', not Nota.Trae('Datos ('), Nota.Txt);
  Deploy(T, R, P1, 'Debug');
  // un `not in` sobre una negativa que no es JSON ({}) pasaria sin medir nada (revisor del paisaje de la 1.27)
  Check('D3 fixture: el Deploy de Debug llega a msbuild', R['success'].No and R['errors'].Algo, Copy(T, 1, 600));
  Check('D3 un Deploy de Debug no dice nada', not R.Trae('deployNotThisConfig'), R['deployNotThisConfig'].Txt);
  // D8 (1.29.3, D36; Hermes con Gemma, 21-nov): el E0003 de la conexion (de CodeGear.Deployment.targets) tiene la forma de un
  // mensaje de dcc ("Error: E0003 ...") pero msbuild SI lo clasifico (esta en errors.log): no es un mensaje cortado de dcc, y
  // no va dos veces
  var Errs := R['errors'];
  Check('D8 fixture: el Deploy falla en la conexion con E0003 de CodeGear.Deployment.targets',
    Alguno(Errs.Textos, function(const E: string): Boolean
begin
  Result := E.Contains('E0003') and E.Contains('Deployment.targets');
end), Copy(Errs.Txt, 1, 900));
  Check('D8 cada error del Deploy una sola vez en errors[] (ROJO sin el arreglo: dos copias)',
    Length(Errs.Lista) = Length(Menos(Errs.Textos, nil)), Copy(Errs.Txt, 1, 900));
  Check('D8 sin BUILD-074: no son mensajes de dcc que msbuild no clasifico (ROJO sin el arreglo)',
    not R.Trae('cutMessagesNote'), R['cutMessagesNote'].Txt);
  T := Llama('delphi_config', ['command', 'add-deployfile', 'platform', 'Linux64', 'path', 'datos.txt', 'config', 'Release',
    'project', P1]);
  Check('D4 fixture: anadido tambien a Release', T.Contains('configuration Release only'), Copy(T, 1, 300));
  Deploy(T, R, P1, 'Release');
  Check('D4 fixture: el Deploy de Release llega a msbuild', R['success'].No and R['errors'].Algo, Copy(T, 1, 600));
  Check('D4 con el fichero en las dos, nada', not R.Trae('deployNotThisConfig'), R['deployNotThisConfig'].Txt);
  // D6: sin configuraciones declaradas (como CF1 de test_contratos_1222): el build acepta cualquiera
  T3 := TextoUtf8(P3);
  EscribeCrudo(P3, #$EF#$BB#$BF + AUtf8(TRegEx.Replace(T3, '(?s)\s*<BuildConfiguration Include=.*?</BuildConfiguration>', '')));
  Deploy(T, R, P3, 'Debug');
  Check('D6 fixture: el Deploy de Debug llega a msbuild', R['success'].No and R['errors'].Algo, Copy(T, 1, 600));
  Deploy(T, R, P3, 'Prod');
  Check('D6 fixture: el Deploy de Prod llega a msbuild', R['success'].No and R['errors'].Algo, Copy(T, 1, 600));
  Man3 := TextoUtf8(ChangeFileExt(P3, '') + '.deployproj');
  // por el XML y no por el texto: las dos cadenas sueltas las daba ya la salida de Debug (ProjectOutput) con cualquier 'Prod'
  // en otro sitio. Una DeployFile de clase ProjectOutput del grupo de Linux64 cuya Condition es la de Prod (la suya, o la de
  // su grupo: como las lee EntradasDelManifiesto), y su Include, de la salida de Prod
  var Salidas3 := SalidasDelManifiesto(Man3, 'Linux64');
  Check('D6 el manifiesto gana el binario de Prod (una configuracion sin su entrada de salida)',
    Alguno(Salidas3, function(const X: string): Boolean
begin
  Result := MatchStr(EnDos(X, '|')[0], ['''$(Config)''==''Prod''', '''$(Platform)''==''Linux64'' And ''$(Config)''==''Prod''']) and
    MatchStr('Prod', EnDos(X, '|')[1].Split(['\', '/']));
end), Dice([Junta(Salidas3), Cola(Man3, 900)]));
  Deploy(T, R, P2, 'Debug');
  var Man := R['deployManifest'];
  Check('D5 el manifiesto que se genera en Linux dice lo medido (BUILD-067), no BUILD-005',
    Es(Man.Txt, SN_BUILD_MANIFEST_NEW_LINUX) and not Es(Man.Txt, SN_BUILD_MANIFEST_NEW), Copy(T, 1, 900));
  var Man2 := ChangeFileExt(P2, '') + '.deployproj';
  Man2Leido := TalCual(Man2);
  var Suya := 'Condition="''$(Config)''==''Debug''"';
  var Ilegible_ := Man2Leido.Replace(Suya, 'Condition="Exists(''x'')"');
  Check('D7 fixture: la salida de Debug llevaba su Condition y ahora una que no se sabe leer', Man2Leido.Contains(Suya) and
    not Ilegible_.Contains(Suya) and Man2Leido.Contains('ProjectOutput'), Cola(Man2Leido, 900));
  EscribeCrudo(Man2, #$EF#$BB#$BF + AUtf8(Ilegible_));
  Deploy(T, R, P2, 'Debug');
  Check('D7 fixture: el Deploy de Debug llega a msbuild', R['success'].No and R['errors'].Algo, Copy(T, 1, 600));
  Man2b := TalCual(Man2);
  Check('D7 una salida con una Condition que no se sabe leer no tapa la de Debug: el Deploy la anade',
    Man2b.Contains(Suya) and Man2b.Contains('Exists(''x'')'), Cola(Man2b, 1200));
  RecogeHuellas;
end;

initialization
  Apunta('deploy_config_127', 'lo que despliega otra configuracion y el manifiesto de Linux 1.27 (C)', TDeployConfig127);

end.
