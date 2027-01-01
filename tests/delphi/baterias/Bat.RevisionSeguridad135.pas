unit Bat.RevisionSeguridad135;

{ 1.35, revision entera (17-dic-2026): lo que la jaula y el "el agente no ejecuta nada" dejaban pasar.

  Cada punto MEDIDO antes de arreglarlo, con una sonda inerte contra produccion (la 1.34 con lo de la 1.35 hasta ese
  dia); cada check, ROJO contra ese build.

    S1 un .deployproj escrito por el agente, que el .dproj aun no importaba (un FMX de delphi_create), con un
       <Target> de InitialTargets: el Deploy de Android lo importaba DESPUES del escaneo (EnsureDeployManifest) y
       msbuild corria el target con la cuenta del servicio (la sonda dejo su fichero). Ahora la negativa de peligro
       (BUILD-hazard) y ningun fichero
    S2 un ($I) dentro de un ($I): un .inc de la jaula que incluye C:\Windows\win.ini. Se juzgaba un nivel y dcc
       citaba lo de fuera en su error. Ahora INCLUDE_OUTSIDE y msbuild ni arranca
    S3 (guarda) un ($I) anidado de DENTRO compila: dcc abre su relativo desde la carpeta de la UNIDAD (medido:
       lib\U.pas -> ($I U.inc) -> ($I sub\A.inc) -> ($I B.inc) abre lib\B.inc, y sin el no cae a lib\sub\B.inc)
    S4 preview con style= de un fichero llamado paquetes.lst (un estilo de verdad): su copia en la etapa, con el
       nombre del agente y la ultima, pisaba la lista de paquetes que carga el ayudante ("packages 0/6104" frente a
       110/150). Ahora los paquetes conocidos son los de siempre
    S5 push a un remoto CARPETA con un hook pre-receive: el receive-pack del destino leia SU configuracion y corria
       SU hook (git quita nuestros -c del transporte local). Ahora el push llega y el hook no corre
    S6 un test en su contenedor (delphi_test) veia el entorno de la cuenta del servicio menos DELPHI_MCP_*: medido
       contra produccion, DELPHI_MCP131_TOKEN (una variable de usuario de la cuenta). Ahora el del sistema
       (CreateEnvironmentBlock sin token): una variable que solo tiene el servidor no llega; S6b (guarda) las del
       sistema si (SystemRoot), y el test corre

  De tests\python\test_revision_seguridad_135.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  SECRETO = 'SECRETO_DE_LA_CUENTA_135';

type
  TRevisionSeguridad135 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function Git(const Args: TArray<string>; const Cwd: string = ''): TSalida;
    procedure Hook(const YLeido: string);
    function Conocidos(const J: TJson): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRevisionSeguridad135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TRevisionSeguridad135.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  Escribe(Ruta, Crlf(ElTexto));
end;

function TRevisionSeguridad135.Git(const Args: TArray<string>; const Cwd: string = ''): TSalida;
begin
  Result := Ejecuta(['git'] + Args, Cwd);
end;

procedure TRevisionSeguridad135.Hook(const YLeido: string);
begin
  Escribe(YLeido + '\hooks\pre-receive', '#!/bin/sh'#10'echo corrio > "$GIT_DIR/../MARCA_DEL_HOOK.txt"'#10);
end;

function TRevisionSeguridad135.Conocidos(const J: TJson): string;
begin
  Result := J['packages'].Txt.Split(['/'])[High(J['packages'].Txt.Split(['/']))];
end;

procedure TRevisionSeguridad135.Mide;
begin
  var SRV_ := Base + '\srv';
  // S6: una variable que solo tiene el servidor (como las de usuario de la cuenta del servicio)
  Arranca(['DELPHI_MCP_ALLOW_TESTS=1', SECRETO + '=' + 'inerte'], 600);
  // S1
  var D1 := Jaula + '\s1';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Rs1', 'dir', D1]);
  var P1 := D1 + '\Rs1.dproj';
  var R2 := Llama('delphi_config', ['command', 'add-platform', 'project', P1, 'platform', 'Android64']);
  Check('fixture S1: un FMX con Android64 que no importa su .deployproj', not Fallo(R) and not Fallo(R2) and
    not TalCual(P1).ToLower.Contains('deployproj'), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  var Sonda1 := D1 + '\sonda_s1.txt';
  Guarda(D1 + '\Rs1.deployproj', '''
    <?xml version="1.0" encoding="utf-8"?>
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" InitialTargets="SondaS1">
        <Target Name="SondaS1">
            <WriteLinesToFile File="$(MSBuildProjectDirectory)\sonda_s1.txt" Lines="inerte" Overwrite="true"/>
        </Target>
    </Project>

    ''');
  R := Llama('delphi_build', ['project', P1, 'platform', 'Android64', 'target', 'Deploy'], 600);
  Check('S1 un .deployproj con un <Target> propio, importado por el Deploy tras el escaneo: la negativa de peligro y el ' +
      'target NO corre (ROJO contra la 1.34: la sonda escribia su fichero)', Es(R, SR_BUILD_HAZARD_FMT) and not Existe(Sonda1),
    Dice([Copy(R, 1, 400), Existe(Sonda1)]));
  // S2 / S3
  var D2 := Jaula + '\s2';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Rs2', 'dir', D2 + '\app']);
  var P2 := D2 + '\app\Rs2.dproj';
  var LIB := D2 + '\lib';
  Guarda(LIB + '\ULib.pas', '''
    unit ULib;

    interface

    implementation

    {$I U.inc}

    end.

    ''');
  Guarda(LIB + '\U.inc', '{$I C:\Windows\win.ini}'#10);
  R2 := Llama('delphi_config', ['command', 'add-unit', 'project', P2, 'path', LIB + '\ULib.pas']);
  Check('fixture S2: una consola con una unidad de otra carpeta de la jaula', not Fallo(R) and not Fallo(R2),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  R := Llama('delphi_build', ['project', P2, 'platform', 'Win64'], 600);
  Check('S2 un {$I} de fuera dentro de un {$I} de dentro: INCLUDE_OUTSIDE y dcc no lo abre (ROJO contra la 1.34: ' +
      'compilaba y el error citaba win.ini)', Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and not R.ToLower.Contains('win.ini('),
    Copy(R, 1, 400));
  // S3: el anidado de dentro, desde la carpeta de la unidad
  Guarda(LIB + '\U.inc', '{$I sub\A.inc}'#10);
  Guarda(LIB + '\sub\A.inc', '{$I B.inc}'#10);
  Guarda(LIB + '\B.inc', 'const DesdeLaUnidad = 1;'#10);
  R := TJson.De(Llama('delphi_build', ['project', P2, 'platform', 'Win64'], 600)).Txt;
  Check('S3 (guarda) un {$I} anidado de dentro, que dcc abre desde la carpeta de la unidad, compila como antes',
    TJson.De(R)['success'].Si, Copy(R, 1, 400));
  // S4
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
  end;
  var D4 := Jaula + '\s4';
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Rs4', 'dir', D4]);
  var F4 := Ficheros(D4, '*.fmx')[0];
  var ElTexto := TalCual(F4);
  Guarda(F4, ElTexto.TrimRight.Substring(0, Length(ElTexto.TrimRight) - 3).TrimRight +
    #10'  object Sonda: TClaseQueNoExisteS4'#10'  end'#10'end'#10);
  // los estilos de la instalacion activa, por lo que pone su rsvars.bat (BDSCOMMONDIR)
  var Comun := VariableDeRsvars(Srv, 'BDSCOMMONDIR');
  var Estilos: TArray<string>;
  if Comun <> '' then
    Estilos := Ficheros(Comun + '\Styles', '*.style')
  else
    Estilos := nil;
  if Estilos = nil then
    Writeln('NOTA: no hay un .style de la instalacion en esta maquina: S4 no se mide')
  else
  begin
    var Estilo := Jaula + '\s4estilo\paquetes.lst';
    CreaCarpeta(ExtractFileDir(Estilo));
    CopiaFichero(Estilos[0], Estilo);
    // por stdio no hay enlace de descarga: la imagen a una carpeta de la jaula (out=)
    var Out4 := Jaula + '\s4out' + '\';
    CreaCarpeta(Out4);
    var R0 := TJson.De(Llama('delphi_designer', ['command', 'preview', 'path', F4, 'inline', False, 'out', Out4], 300));
    var R1 := TJson.De(Llama('delphi_designer', ['command', 'preview', 'path', F4, 'inline', False, 'out', Out4, 'style',
      Estilo], 300));
    Check('S4 un estilo llamado paquetes.lst no pisa la lista de paquetes del ayudante: los conocidos, los de siempre ' +
        '(ROJO contra la 1.34: "0/6104", el estilo leido como la lista)', not MatchStr(Conocidos(R0), ['', '0']) and
      (Conocidos(R1) = Conocidos(R0)), Dice([R0['packages'].Txt, R1['packages'].Txt, Copy(R1.Txt, 1, 300)]));
  end;
  // S5
  var D5 := Jaula + '\s5';
  var Y := D5 + '\Y.git';
  var R_2 := D5 + '\R';
  var Marca := D5 + '\MARCA_DEL_HOOK.txt';
  CreaCarpeta(D5);
  var G1 := Git(['init', '-q', '--bare', Y]);
  // el hook con LF: con CRLF, sh leeria la ruta con un \r y la marca saldria con otro nombre, y S5 pasaria verde corriera o no
  // (L3 de la revision 3 de la 1.35)
  Hook(Y);
  var G2 := Git(['init', '-q', R_2]);
  var G3 := Git(['-c', 'user.name=x', '-c', 'user.email=x@x', 'commit', '-q', '--allow-empty', '-m', 'a'], R_2);
  var G4 := Git(['remote', 'add', 'y', Y], R_2);
  var Rama := Git(['branch', '--show-current'], R_2).Texto.Trim;
  Check('fixture S5: un repo con un remoto carpeta (bare) que tiene un hook pre-receive',
    (G1.Codigo = 0) and (G2.Codigo = 0) and (G3.Codigo = 0) and (G4.Codigo = 0) and (Rama <> ''));
  // control positivo: el MISMO hook en otro destino, empujado con git a pelo, SI escribe su marca (si no, S5 no mediria nada)
  var YC := D5 + '\control\Yc.git';
  Git(['init', '-q', '--bare', YC]);
  Hook(YC);
  Git(['push', '-q', YC, Rama], R_2);
  Check('control S5: git a pelo corre ese hook (escribe su marca)', Existe(D5 + '\control\MARCA_DEL_HOOK.txt'));
  R := Llama('delphi_git', ['repo', R_2, 'command', 'push', 'remote', 'y', 'ref', Rama], 120);
  var Llego := (Git(['--git-dir', Y, 'rev-parse', '--verify', '-q', 'refs/heads/' + Rama]).Codigo = 0);
  Check('S5 push a un remoto carpeta: llega, y el hook del destino NO corre (ROJO contra la 1.34: corria con la cuenta ' +
      'del servicio)', not Fallo(R) and Llego and not Existe(Marca), Dice([Copy(R, 1, 300), Llego, Existe(Marca)]));
  // S6
  var D6 := Jaula + '\s6';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Rs6Tests', 'dir', D6]);
  var Dpr6 := D6 + '\Rs6Tests.dpr';
  var T := TalCual(Dpr6);
  // solo si existen: nunca un valor
  var N := T.Replace('    Writeln(''Rs6Tests running'');', '    if GetEnvironmentVariable(''' + SECRETO +
    ''') <> '''' then Writeln(''SONDA S6 SECRETO EXISTE'') else Writeln(''SONDA S6 SECRETO NO'');'#10'    if ' +
        'GetEnvironmentVariable(''SystemRoot'') <> '''' then Writeln(''SONDA S6b SYSTEMROOT SI'') else Writeln(''SONDA ' +
        'S6b SYSTEMROOT NO'');'#10'    Writeln(''PASS s6'');');
  Guarda(Dpr6, N);
  Check('fixture S6: un test de consola que dice si ve la variable (nunca su valor)', not Fallo(R) and (N <> T),
    Dice([Copy(R, 1, 200), Cola(T, 300)]));
  R := Llama('delphi_test', ['command', 'run', 'project', D6 + '\Rs6Tests.dproj'], 600);
  var J := TJson.De(R);
  var LaCola := J['outputTail'];
  Check('S6 un test en su contenedor no ve una variable que solo tiene el servidor (ROJO contra la 1.34: la veia, como ' +
      'DELPHI_MCP131_TOKEN en produccion)', J['sandboxed'].Si and LaCola.Trae('SONDA S6 SECRETO NO'), Copy(R, 1, 500));
  Check('S6b (guarda) las del sistema si le llegan (SystemRoot) y el test pasa', LaCola.Trae('SONDA S6b SYSTEMROOT SI') and
    (J['passed'].Num = 1), Copy(R, 1, 500));
end;

initialization
  Apunta('revision_seguridad_135', '1.35: lo que la revision entera encontro en la jaula y en lo que se ejecuta',
    TRevisionSeguridad135);

end.
