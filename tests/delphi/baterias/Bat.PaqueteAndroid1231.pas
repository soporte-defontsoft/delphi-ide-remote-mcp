unit Bat.PaqueteAndroid1231;

{ 1.23.1 (V117) - the package an Android Deploy declares is the one the
  packager left, by ONE namer (Lsp.Dproj.PaqueteDeAndroid) with the judge's
  grammar (CodeGear.Deployment.targets, APK_FILENAME): the output folder of THAT
  build ($(APK_OutputDir), the effective DCC_ExeOutput), its project folder,
  bin\ and the project's name, .aab for a store build of Android64. It was
  composed by hand as <Platform>\<Config>\<name>\bin\<name>.apk. Measured on
  28-oct-2026 against the build of V114 (eddf7b6):

    P1 control: a new FMX project, Android64 Deploy: the .apk in
       Android64\Debug\<name>\bin, with BUILD-040
    P2 set-output Compiled and Deploy again: the build declared the OLD .apk of
       P1 (the hand-made path still existed) while the new one was in
       Compiled\Android64\Debug\<name>\bin
    P3 a project with set-output before its FIRST Deploy: no .apk at the
       hand-made path, so the build declared the .so

  P2 and P3 are RED against the build before (pass its exe as argument); P1 is
  green with both. The .aab (a store build needs the project's keystore) is the
  DUnitX test ElPaqueteDeAndroidComoLoComponeElJuez.

  De tests\python\test_paquete_android_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPaqueteAndroid1231 = class(TPrueba)
  strict private
    function Proyecto(const Nombre: string): string;
    procedure Deploy(out ASale1: TJson; out ASale2: string; const Dproj: string);
    function Esperado(const Dproj: string; const Trozos: TArray<string>): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TPaqueteAndroid1231.SitioDelExe: string;
begin
  Result := '';
end;

{ Un FMX nuevo con Android64: su .dproj. }
function TPaqueteAndroid1231.Proyecto(const Nombre: string): string;
begin
  var D := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', Nombre, 'dir', D]);
  Check(Format('preparacion: el FMX %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  var Dproj := D + '\' + Nombre + '.dproj';
  R := Llama('delphi_config', ['command', 'add-platform', 'project', Dproj, 'platform', 'Android64']);
  Check(Format('preparacion: Android64 en %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  Result := Dproj;
end;

{ delphi_build Deploy de Android64: (json, output en su forma real y larga). }
procedure TPaqueteAndroid1231.Deploy(out ASale1: TJson; out ASale2: string; const Dproj: string);
begin
  var J := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Android64', 'target', 'Deploy'], 900));
  var Salida: string;
  if J['output'].Algo then
    Salida := Larga(RutaReal(J.Debe('output').Txt)).ToLower
  else
    Salida := '';
  ASale1 := J;
  ASale2 := Salida;
end;

function TPaqueteAndroid1231.Esperado(const Dproj: string; const Trozos: TArray<string>): string;
begin
  var Nombre := ChangeFileExt(ExtractFileName(Dproj), '');
  Result := Larga(ExtractFileDir(Dproj) + '\' + string.Join('\', Trozos) + '\' + Nombre + '\bin\' + Nombre + '.apk').ToLower;
end;

procedure TPaqueteAndroid1231.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 900);
  // P1 / P2
  var D1 := Proyecto('Pk');
  var J: TJson;
  var Salida: string;
  Deploy(J, Salida, D1);
  var Apk1 := Esperado(D1, ['Android64', 'Debug']);
  Check('P1 control: el Deploy declara el .apk de Android64\Debug\Pk\bin, con BUILD-040', J['success'].Si and
    (Salida = Apk1) and TFile.Exists(Apk1) and Abre(J['outputNote'].Txt, SN_BUILD_APK_NOTE),
    Dice([Salida, Copy(J.Txt, 1, 300)]));
  var R := Llama('delphi_config', ['command', 'set-output', 'project', D1]);
  Check('P2 preparacion: set-output Compiled', not Fallo(R), Copy(R, 1, 200));
  Deploy(J, Salida, D1);
  var Apk2 := Esperado(D1, ['Compiled', 'Android64', 'Debug']);
  Check('P2 tras set-output, el Deploy declara el .apk NUEVO de Compiled, no el viejo de al lado', J['success'].Si and
    (Salida = Apk2) and TFile.Exists(Apk2) and TFile.Exists(Apk1) and (SelloDe(Apk2) >= SelloDe(Apk1)),
    Dice([Salida, Copy(J.Txt, 1, 300)]));
  // P3
  var D3 := Proyecto('Pk3');
  R := Llama('delphi_config', ['command', 'set-output', 'project', D3]);
  Check('P3 preparacion: set-output Compiled antes del primer Deploy', not Fallo(R), Copy(R, 1, 200));
  Deploy(J, Salida, D3);
  var Apk3 := Esperado(D3, ['Compiled', 'Android64', 'Debug']);
  Check('P3 su primer Deploy con salida propia declara su .apk (no el .so), con BUILD-040', J['success'].Si and
    (Salida = Apk3) and TFile.Exists(Apk3) and Abre(J['outputNote'].Txt, SN_BUILD_APK_NOTE),
    Dice([Salida, Copy(J.Txt, 1, 300)]));
  Cierra(Srv);
end;

initialization
  Apunta('paquete_android_1231', 'paquete-android-1231 battery', TPaqueteAndroid1231);

end.
