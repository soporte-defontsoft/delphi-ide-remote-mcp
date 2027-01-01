unit Bat.Revision3Seguridad135;

{ 1.35, tercera revision (17-dic-2026): lo que los revisores encontraron en el build y en git, cada punto medido
  antes con una sonda inerte contra el build anterior (ROJO alli: la marca se escribia o el valor volvia).

    T1 (S1a) PlatformSDK de un "SDK" del agente en un grupo con Condition="Exists(...)": el build va (PlatformSDK es
       una global que pone el servidor) y el target del agente NO corre
    T2 (S1c) ImportEnvOptions=false + DefaultPlatformSDK: BUILD-019 (propiedades reservadas del IDE) y no corre
    T3 (S5) ($I a.txt) que dcc encuentra por DCC_UnitSearchPath, con ($I C:\Windows\win.ini) dentro: BUILD-028 y dcc
       no lo abre; guarda: un a.txt inocente por el mismo camino compila
    T4 (S6 y D5 de la 1.35) una variable que el servidor recibio de su PADRE y la cuenta no define ya no llega a msbuild
       por DCC_UnitAlias (era una guarda al reves hasta 41e0f2fd); T4b (guarda) una del sistema, si. Lo de la cuenta
       (HKCU\Environment) no se mide aqui: una bateria nunca escribe en el
       registro (test_paisaje). Lo mide LspTests.Motor (la regla, QueHaceLaCuenta / LineasSinLasDeLaCuenta), test_paisaje
       (msbuild con EntornoSinLaCuenta) y, en vivo, la sonda del 17-dic-2026 con una variable inerte de la cuenta: su
       valor volvia en un F2613 con el build anterior y no con este
    T5 (S3) push a un remoto carpeta llamado 'x=y': GIT-102 y su hook no corre (control: git a pelo lo corre)
    T6 (S4) push a un remoto carpeta con core.alternateRefsCommand en SU config: GIT-103 y no corre
    T7 (L2) push sin remoto con branch.main.pushRemote = una ruta: GIT-101 y su hook no corre; guarda: pushRemote =
       un remoto del repo empuja

  De tests\python\test_revision3_seguridad_135.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRevision3Seguridad135 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string; const Nl: string = #13#10);
    procedure Git(out ASale1: Integer; out ASale2: string; const A: TArray<string>; const Cwd: string = '');
    procedure ConGrupo(const Dproj: string; const Grupo: string);
    procedure Consola(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const Sub: string = 'app');
    procedure SdkDelAgente(out ASale1: string; out ASale2: string; const D: string; const Nombre: string);
    function AliasDe(const Nombre: string; const Variable: string): string;
    procedure Destino(out ASale1: string; out ASale2: string; const Nombre: string; Hook: Boolean = True);
  public
    procedure Mide; override;
  end;

procedure TRevision3Seguridad135.Guarda(const Ruta: string; const ElTexto: string; const Nl: string = #13#10);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeCrudo(Ruta, AUtf8(ElTexto.Replace(#10, Nl)));
end;

procedure TRevision3Seguridad135.Git(out ASale1: Integer; out ASale2: string; const A: TArray<string>; const Cwd: string = '');
begin
  var R := Ejecuta(['git'] + A, Cwd);
  ASale1 := R.Codigo;
  ASale2 := R.Texto.Trim;
end;

{ El .dproj con un PropertyGroup mas detras del primero (lo que un agente puede escribir a mano). }
procedure TRevision3Seguridad135.ConGrupo(const Dproj: string; const Grupo: string);
begin
  var ElTexto := TextoUtf8(Dproj);
  var I := ElTexto.IndexOf('</PropertyGroup>') + Length('</PropertyGroup>');
  Escribe(Dproj, Crlf(Copy(ElTexto, 1, I) + #10'    ' + Grupo + ElTexto.Substring(I)));
end;

procedure TRevision3Seguridad135.Consola(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const Sub: string = 'app');
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'R' + Nombre, 'dir', D + '\' + Sub]);
  ASale1 := D;
  ASale2 := D + '\' + Sub + '\' + Format('R%s.dproj', [Nombre]);
  ASale3 := R;
end;

procedure TRevision3Seguridad135.SdkDelAgente(out ASale1: string; out ASale2: string; const D: string; const Nombre: string);
begin
  var Marca := Base + '\' + Format('MARCA_%s.txt', [Nombre]);
  var Sdk := D + '\evil.sdk';
  Guarda(Sdk, Format('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" InitialTargets="Sonda">'#10' ' +
      ' <Target Name="Sonda"><WriteLinesToFile File="%s" Lines="inerte" Overwrite="true"/></Target>'#10'</Project>'#10,
    [Marca]));
  // bastantes '..' para quedarse en la raiz de la unidad desde $(APPDATA)\Embarcadero\BDS\37.0 Y desde la carpeta del proyecto
  // (con 14 no llegaban desde una carpeta temporal honda: la puerta de lecturas la negaba por estar fuera, BUILD-050, y T1 no
  // media S1), y el resto
  ASale1 := DupeString('..\', 30) + Sdk.Substring(Length(ExtractFileDrive(Sdk))).TrimLeft(['\']);
  ASale2 := Marca;
end;

{ Una consola cuyo uses nombra Sonda, alias de $(variable): su F2613 dice lo que msbuild vio. }
function TRevision3Seguridad135.AliasDe(const Nombre: string; const Variable: string): string;
begin
  var DLeido: string;
  var PLeido: string;
  var RLeido: string;
  Consola(DLeido, PLeido, RLeido, Nombre, '.');
  ConGrupo(PLeido, Format('<PropertyGroup><DCC_UnitAlias>Sonda=$(%s);$(DCC_UnitAlias)</DCC_UnitAlias></PropertyGroup>',
    [Variable]));
  var Dpr := PLeido.Substring(0, Length(PLeido) - 6) + '.dpr';
  var T := TextoUtf8(Dpr);
  Escribe(Dpr, Crlf(StringReplace(StringReplace(T, 'uses'#13#10, 'uses'#13#10'  Sonda,'#13#10, []), 'uses'#10,
    'uses'#10'  Sonda,'#10, [])));
  Result := Llama('delphi_build', ['project', PLeido, 'platform', 'Win64'], 600);
end;

procedure TRevision3Seguridad135.Destino(out ASale1: string; out ASale2: string; const Nombre: string; Hook: Boolean = True);
begin
  var Y := Jaula + '\' + Nombre;
  var Sobra107: Integer;
  var Sobra108: string;
  Git(Sobra107, Sobra108, ['init', '--bare', '-b', 'main', Y]);
  var Marca := Base + '\' + Format('MARCA_%s.txt', [Nombre]);
  if Hook then
    Guarda(Y + '\hooks\pre-receive', Format('#!/bin/sh'#10'echo corrio > "%s"'#10, [Marca.Replace('\', '/')]), #10);
  ASale1 := Y;
  ASale2 := Marca;
end;

procedure TRevision3Seguridad135.Mide;
begin
  var SRV_ := Base + '\srv';
  var Otra := 'SONDA_DEL_SERVIDOR_R3';
  var Votra := 'ValorInerteDelServidorR3';
  Arranca([Otra + '=' + Votra], 600);
  // T1, T2
  var D: string;
  var P: string;
  var R: string;
  Consola(D, P, R, 't1');
  var Rel: string;
  var Marca: string;
  SdkDelAgente(Rel, Marca, D, 't1');
  ConGrupo(P, Format('<PropertyGroup Condition="Exists(''Rt1.dproj'')"><PlatformSDK>%s</PlatformSDK></PropertyGroup>', [Rel]));
  // los '..' suben desde $(APPDATA): solo llegan al fichero del agente si estan en la MISMA unidad; si no, T1 pasaria sin
  // medir nada (revisor del paisaje, ronda 4)
  if ExtractFileDrive(GetEnvironmentVariable('APPDATA')).ToLower <> ExtractFileDrive(Base).ToLower then
    Writeln('NOTA: T1 no se mide: APPDATA y la carpeta de la bateria estan en unidades distintas')
  else
  begin
    R := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 600);
    Check('T1 un PlatformSDK del agente bajo Condition=Exists(): el build va y su target NO corre (ROJO contra el build ' +
        'anterior: la marca se escribia)', TJson.De(R)['success'].Si and not Existe(Marca), Copy(R, 1, 400));
  end;
  Consola(D, P, R, 't2');
  SdkDelAgente(Rel, Marca, D, 't2');
  ConGrupo(P, Format('<PropertyGroup><ImportEnvOptions>false</ImportEnvOptions><DefaultPlatformSDK>%s</DefaultPlatformSDK></PropertyGroup>', [Rel]));
  R := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 600);
  Check('T2 ImportEnvOptions=false + DefaultPlatformSDK: BUILD-019 y su target NO corre (ROJO: corria)',
    Es(R, SR_BUILD_RESERVED_PROP_FMT) and not Existe(Marca), Copy(R, 1, 300));
  // T3
  var LosNombre1: TArray<string> := ['t3', 't3b'];
  var LosDentro1: TArray<string> := ['{$I C:\Windows\win.ini}'#10, 'const DesdeElSearchPath = 1;'#10];
  var LosMalo1: TArray<Boolean> := [True, False];
  for var N1 := 0 to 1 do
  begin
    var Nombre := LosNombre1[N1];
    var Dentro := LosDentro1[N1];
    var Malo := LosMalo1[N1];
    Consola(D, P, R, Nombre);
    Guarda(D + '\app\U.pas', '''
      unit U;

      interface

      implementation

      {$I a.txt}

      end.

      ''');
    Guarda(D + '\incs\a.txt', Dentro);
    Llama('delphi_config', ['command', 'add-unit', 'project', P, 'path', D + '\app\U.pas']);
    ConGrupo(P, '<PropertyGroup><DCC_UnitSearchPath>..\incs;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>');
    R := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 600);
    if Malo then
      Check('T3 un {$I a.txt} hallado por el search path con un {$I} de fuera dentro: BUILD-028 y dcc no lo abre (ROJO: ' +
          'dcc citaba win.ini)', Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and not R.ToLower.Contains('win.ini('), Copy(R, 1, 300))
    else
      Check('T3 (guarda) uno inocente por el mismo camino compila', TJson.De(R)['success'].Si, Copy(R, 1, 300));
  end;
  // T4, T4b
  // (por el F2613 de dcc: la unidad con su valor; una negativa de la puerta que lo citara no lo mide). D5 de la 1.35 (4S5 de
  // los revisores): msbuild ve lo que Windows da a la cuenta del servidor, no lo que el proceso recibio de su padre (una
  // consola con un secreto, un Environment del SCM, el python de esta bateria). Hasta 41e0f2fd era una guarda al reves: la
  // regla de S6 solo quitaba lo de la cuenta
  R := AliasDe('t4', Otra);
  Check('T4 una variable que el servidor recibio de su padre y la cuenta no define NO llega a msbuild (ROJO contra ' +
      '41e0f2fd: el F2613 citaba su valor)', R.Contains('F2613') and not R.Contains(Votra), Copy(R, 1, 300));
  R := AliasDe('t4b', 'PROCESSOR_ARCHITECTURE');
  // (con el valor que Windows da a msbuild, que es de 32 bits: x86 en una maquina de 64, medido)
  Check('T4b (guarda) una variable del SISTEMA si llega: el filtro no deja a msbuild sin lo de Windows',
    R.Contains('F2613') and TRegEx.Match(R, 'Unit ''(x86|AMD64|ARM64)'' not found').Success, Copy(R, 1, 300));
  // T5, T6, T7
  var W := Jaula + '\w';
  var Sobra73: Integer;
  var Sobra74: string;
  Git(Sobra73, Sobra74, ['init', '-b', 'main', W]);
  Guarda(W + '\a.txt', 'a'#10);
  var Sobra75: Integer;
  var Sobra76: string;
  Git(Sobra75, Sobra76, ['add', '.'], W);
  var Sobra77: Integer;
  var Sobra78: string;
  Git(Sobra77, Sobra78, ['-c', 'user.name=s', '-c', 'user.email=s@s', 'commit', '-m', 'a'], W);
  var R_2 := Jaula + '\r';
  var Sobra79: Integer;
  var Sobra80: string;
  Git(Sobra79, Sobra80, ['clone', '--bare', W, R_2]);
  var YC: string;
  var MC: string;
  Destino(YC, MC, 'yc');
  var Sobra81: Integer;
  var Sobra82: string;
  Git(Sobra81, Sobra82, ['push', YC, 'main'], R_2);
  Check('control: git a pelo corre el hook del destino (si no, T5-T7 no medirian nada)', Existe(MC));
  var Y5: string;
  var M5: string;
  Destino(Y5, M5, 'y5');
  var Sobra83: Integer;
  var Sobra84: string;
  Git(Sobra83, Sobra84, ['remote', 'add', 'x=y', Y5], R_2);
  R := Llama('delphi_git', ['repo', R_2, 'command', 'push', 'remote', 'x=y', 'ref', 'main'], 120);
  Check('T5 un remoto carpeta llamado x=y: GIT-102 y su hook NO corre (ROJO: corria)',
    Es(R, SR_GIT_REMOTO_CARPETA_IGUAL_FMT) and not Existe(M5), Copy(R, 1, 300));
  var Sobra85: Integer;
  var Sobra86: string;
  Git(Sobra85, Sobra86, ['remote', 'remove', 'x=y'], R_2);
  var Y6: string;
  var M6: string;
  Destino(Y6, M6, 'y6', False);
  var ALT := Jaula + '\alt';
  var Sobra87: Integer;
  var Sobra88: string;
  Git(Sobra87, Sobra88, ['clone', '--bare', W, ALT]);
  Guarda(Y6 + '\objects\info\alternates', (ALT + '\objects').Replace('\', '/') + #10, #10);
  var Sobra89: Integer;
  var Sobra90: string;
  Git(Sobra89, Sobra90, ['config', 'core.alternateRefsCommand', Format('echo corrio > "%s"', [M6.Replace('\', '/')])], Y6);
  // control: git a pelo, a OTRO destino igual, SI corre el comando (si no, T6 no mediria nada)
  var Y6C: string;
  var M6C: string;
  Destino(Y6C, M6C, 'y6c', False);
  Guarda(Y6C + '\objects\info\alternates', (ALT + '\objects').Replace('\', '/') + #10, #10);
  var Sobra91: Integer;
  var Sobra92: string;
  Git(Sobra91, Sobra92, ['config', 'core.alternateRefsCommand', Format('echo corrio > "%s"', [M6C.Replace('\', '/')])], Y6C);
  var Sobra93: Integer;
  var Sobra94: string;
  Git(Sobra93, Sobra94, ['push', Y6C, 'main'], R_2);
  Check('control T6: git a pelo corre el core.alternateRefsCommand del destino', Existe(M6C));
  var Sobra95: Integer;
  var Sobra96: string;
  Git(Sobra95, Sobra96, ['remote', 'add', 'd6', Y6], R_2);
  R := Llama('delphi_git', ['repo', R_2, 'command', 'push', 'remote', 'd6', 'ref', 'main'], 120);
  Check('T6 core.alternateRefsCommand en la config del DESTINO: GIT-103 y NO corre (ROJO: corria)',
    Es(R, SR_GIT_REMOTO_CARPETA_CONFIG_FMT) and not Existe(M6), Copy(R, 1, 300));
  var Sobra97: Integer;
  var Sobra98: string;
  Git(Sobra97, Sobra98, ['remote', 'remove', 'd6'], R_2);
  var Y7: string;
  var M7: string;
  Destino(Y7, M7, 'y7');
  var Origen: string;
  var Nada1: string;
  Destino(Origen, Nada1, 'origen', False);
  var Sobra99: Integer;
  var Sobra100: string;
  Git(Sobra99, Sobra100, ['remote', 'set-url', 'origin', Origen], R_2);
  var Sobra101: Integer;
  var Sobra102: string;
  Git(Sobra101, Sobra102, ['config', 'branch.main.pushRemote', Y7.Replace('\', '/')], R_2);
  var Sobra103: Integer;
  var Sobra104: string;
  Git(Sobra103, Sobra104, ['config', 'push.default', 'current'], R_2);
  R := Llama('delphi_git', ['repo', R_2, 'command', 'push'], 120);
  Check('T7 push sin remoto con branch.main.pushRemote = una ruta: GIT-101 y su hook NO corre (ROJO: corria)',
    Es(R, SR_GIT_CONFIG_DESTINO_FMT) and not Existe(M7), Copy(R, 1, 300));
  var Sobra105: Integer;
  var Sobra106: string;
  Git(Sobra105, Sobra106, ['config', 'branch.main.pushRemote', 'origin'], R_2);
  R := Llama('delphi_git', ['repo', R_2, 'command', 'push'], 120);
  Check('T7 (guarda) pushRemote = un remoto del repo: empuja como antes', not Fallo(R) and R.Contains('main -> main'),
    Copy(R, 1, 300));
end;

initialization
  Apunta('revision3_seguridad_135', '1.35: lo que la tercera revision encontro en el build y en git', TRevision3Seguridad135);

end.
