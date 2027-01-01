unit Bat.BuildSinCmd1182;

{ 2an de la 1.18.2: el build no pasa por cmd.exe (David, 13-oct: "un agente
  pide una operacion, nunca ejecuta nada"; CLAUDE.md, "An agent asks for an
  operation"). msbuild se lanzaba como cmd.exe /c "rsvars.bat && msbuild ...",
  con la configuracion, el perfil y el dispositivo del agente en esa linea, y
  heredando el entorno ENTERO del servidor - su configuracion incluida
  (DELPHI_MCP_ROOTS, el token...). Ahora msbuild.exe se lanza directo
  (CreateProcess), con el entorno de rsvars.bat leido por EL lector
  (Lsp.Discovery.VariablesDeRsVars) y sin las DELPHI_MCP_* (EntornoSinConfiguracion,
  el mismo de delphi_test).

  El rojo es de COMPORTAMIENTO, sin inyectar nada: un .dproj con un <Target>
  inerte (un <Message>, que no pide AllowBuildScripts) que imprime lo que msbuild
  ve del entorno. En produccion sale la jaula; con el arreglo, vacio.

    E1 msbuild NO ve $(DELPHI_MCP_ROOTS) (rojo en produccion: la ruta de la jaula)
    E2 ...ni $(DELPHI_MCP_ALLOW_TESTS)
    E3 control: una variable del SISTEMA (SystemRoot) SI llega: el entorno no se vacia (msbuild
       necesita PATH, TEMP, SystemRoot...); y una que el servidor recibio de su padre (MARCA_2AN_1182,
       esta bateria) y Windows no da a su cuenta, NO (D5 de la 1.35; hasta 41e0f2fd era el control)
    E4 control: las de rsvars.bat llegan aunque el servidor no las tenga
       ($(FrameworkVersion) y $(BDSCOMMONDIR)): sin cmd, las pone EL lector
    E5 el build compila (el Target corre DESPUES de Build: si no compila, no hay
       sonda)
    E6 un msbuild.bat que el agente deja en la carpeta de su proyecto NO se
       ejecuta, y compila el msbuild de verdad. Con cmd.exe en medio, cmd busca
       'msbuild' PRIMERO en su cwd, que desde 2ak es esa carpeta: en produccion
       (cfea828) el .bat corria con la cuenta del servicio (medido el 13-oct con
       este mismo .bat inerte: crea un marcador y sale con 1).

  OJO, medido: el harness de Claude pone NoDefaultCurrentDirectoryInExePath=1,
  que le quita a cmd esa busqueda, y el servicio NO la tiene (ni de usuario ni de
  maquina). mc.entorno se la QUITA a todo servidor de prueba (y esta bateria, por
  si acaso, tambien): con ella heredada, E6 pasaba en verde contra produccion (la
  primera sonda salio negativa por eso).

  La config con espacio ("Release Plus") la mide test_config_1181 (C4/C4b).

  De tests\python\test_build_sin_cmd_1182.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  SONDA = '<Target Name="Sonda2an" AfterTargets="Build"><Message Importance="high" Text="SONDA2AN ' +
      'ROOTS=[$(DELPHI_MCP_ROOTS)] TESTS=[$(DELPHI_MCP_ALLOW_TESTS)] OTRA=[$(MARCA_2AN_1182)] ' +
      'FWVER=[$(FrameworkVersion)] BDSCOMMON=[$(BDSCOMMONDIR)] SYS=[$(SystemRoot)]"/></Target>';

type
  TBuildSinCmd1182 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TBuildSinCmd1182.Mide;
begin
  // lo de rsvars.bat FUERA del entorno del servidor: si msbuild lo ve, lo puso quien lanza msbuild (rsvars por cmd antes, EL
  // lector ahora), no la herencia
  var Fuera := Cada(['BDS', 'BDSINCLUDE', 'BDSCOMMONDIR', 'LANGDIR', 'FRAMEWORKDIR', 'FRAMEWORKVERSION', 'FRAMEWORKSDKDIR',
    'PLATFORMSDK', 'NODEFAULTCURRENTDIRECTORYINEXEPATH'], function(K: string): string
begin
  Result := K + '='; // vacia: sin ella
end);
  var Skip: string := '';
  Arranca(['DELPHI_MCP_ALLOW_TESTS=1', 'MARCA_2AN_1182=visible'] + Fuera, 600, Base);
  var D := Jaula + '\Sonda2an';
  var R := Llama('delphi_create', ['kind', 'project-console', 'dir', D, 'name', 'Sonda2an']);
  var Hit := Ficheros(D, 'Sonda2an.dproj', True);
  if Hit = nil then
  begin
    // que delphi_create no deje el proyecto es un fallo del servidor, no un salto: salia SIN CHECKS y en verde (revisor de
    // baterias de la 1.27)
    Check('fixture: delphi_create deja el proyecto de la sonda', False, Copy(R, 1, 200));
  end
  else
  begin
    var Dproj := Hit[0];
    var Raw := Crudo(Dproj);
    var Bom := Raw.StartsWith('ï»¿');
    var Xml := SinMarca(DeUtf8(Raw));
    Exige(Veces('</Project>', Xml) = 1, 'xml.count(''</Project>'') == 1');
    Xml := Xml.Replace('</Project>', SONDA + #13#10'</Project>');
    EscribeCrudo(Dproj, IfThen(Bom, 'ï»¿', '') + AUtf8(Xml));
    R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug', 'verbosity', 'normal'], 600);
    if R.Contains(SE_BUILD_RAD_STUDIO_INSTALLATION_DISCOVERED) then
      Skip := 'no hay RAD Studio en esta maquina'
    else
    begin
      var M := TRegEx.Match(R, 'SONDA2AN ROOTS=\[(.*?)\] TESTS=\[(.*?)\] OTRA=\[(.*?)\] FWVER=\[(.*?)\] ' +
          'BDSCOMMON=\[(.*?)\] SYS=\[(.*?)\]');
      Check('E5 el build compila y la sonda (un <Message> despues de Build) habla', M.Success and
        R.Replace('"success":true', '"success": true').Contains('"success": true'), Copy(R, 1, 600));
      if M.Success then
      begin
        var Roots := M.Groups[1].Value;
        var Tests := M.Groups[2].Value;
        var Otra := M.Groups[3].Value;
        var Fwver := M.Groups[4].Value;
        var Bdscommon := M.Groups[5].Value;
        var Sistema := M.Groups[6].Value;
        Check('E1 msbuild NO ve DELPHI_MCP_ROOTS (la configuracion del servidor)', Roots = '', Roots);
        Check('E2 ...ni DELPHI_MCP_ALLOW_TESTS', Tests = '', Tests);
        Check('E3 control: una variable del sistema SI llega (el entorno no se vacia)', Sistema.Trim <> '', Sistema);
        Check('E3b una que el servidor recibio de su padre y Windows no da a su cuenta NO llega (D5 de la 1.35; ROJA ' +
            'contra 41e0f2fd)', Otra = '', Otra);
        // FrameworkVersion y BDSCOMMONDIR: solo las pone rsvars.bat (LANGDIR no vale: los targets de Embarcadero la redefinen,
        // sale " '' " con cmd y sin el, medido el 13-oct)
        Check('E4 control: las de rsvars.bat llegan sin que el servidor las tenga ($(FrameworkVersion), $(BDSCOMMONDIR))',
          (Fwver.Trim <> '') and (Bdscommon.Trim <> ''), Dice([Fwver, Bdscommon]));
      end;
      // E6 un msbuild.bat plantado en la carpeta del proyecto
      D := Jaula + '\Planta2an';
      Llama('delphi_create', ['kind', 'project-console', 'dir', D, 'name', 'Planta2an']);
      Hit := Ficheros(D, 'Planta2an.dproj', True);
      if Hit <> nil then
      begin
        var Dir := ExtractFileDir(Hit[0]);
        var Marca := Dir + '\marcador.txt';
        EscribeDos(Dir + '\msbuild.bat', '@echo off'#13#10'echo plantado> "%~dp0marcador.txt"'#13#10'exit /b 1'#13#10);
        R := Llama('delphi_build', ['project', Hit[0], 'platform', 'Win64', 'config', 'Debug'], 600);
        Check('E6 un msbuild.bat plantado en la carpeta del proyecto NO se ejecuta (y compila el de verdad)',
          not Existe(Marca) and R.Replace(' ', '').Contains('"success":true'), Dice([Existe(Marca), Copy(R, 1, 300)]));
      end
      else
        Check('E6 delphi_create dejo el proyecto de la planta', False, '');
    end;
  end;
  if Skip <> '' then
    NoMide(Skip);
end;

initialization
  Apunta('build_sin_cmd_1182', 'build sin cmd.exe 1182 (2an)', TBuildSinCmd1182);

end.
