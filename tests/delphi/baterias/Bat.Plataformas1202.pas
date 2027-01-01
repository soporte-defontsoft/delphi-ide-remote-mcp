unit Bat.Plataformas1202;

{ Lo que es cada plataforma lo decia su NOMBRE, a mano en ~20 sitios
  (StartsWith('Win'), StartsWith('Android')...), y tres preguntas distintas
  compartian una respuesta: "se compila aqui" valia por "corre aqui" y por
  "no despliega por PAServer". Medido el 18-oct-2026 en produccion: view decia
  needsProfileForDeploy=true para Android64 con "Android takes no profile" al
  lado; set-profile escribia <Profile> en Android64 (el primer Deploy fallaba
  E8712 y los siguientes decian "Deployed through profile zorin-desktop" con el
  .apk aqui) y aceptaba un perfil de Windows para Linux64 (set-sdk SI mira la
  plataforma de su .sdk); y delphi_test ejecutaba un WinARM64EC en este x64:
  0xC0000005 y la culpa al runner. Ahora: UNA tabla en Lsp.Dproj (sistema,
  maquina, ABI), el juez del perfil en Lsp.Discovery (su Profile_platform, por
  sistema: un Mac sirve a OSX e iOS) y Windows dice que maquinas corre.

    P1 view: Android64 needsProfileForDeploy=false y needsSDKForBuild=true
       (ROJO en produccion); Linux64 true/true y Win64 false/true (control: desde la 1.30 un Deploy de Win64
       lleva perfil, como pide el juez del IDE, _VerifyProfile; era false/false)
    P2 set-profile Android64: CFG-123 y el .dproj intacto (ROJO: CFG-014)
    P3 set-profile Linux64 con un perfil de Windows: CFG-124 nombrando el que
       sirve, .dproj intacto (ROJO); P3b control: el de Linux SI (CFG-014)
    P4 Deploy Android64 con profile=: CFG-123 antes de msbuild (ROJO)
    P5 Deploy Linux64 con un perfil de Windows: CFG-124 antes de msbuild y de
       marcar su host (ROJO)
    P6 delphi_test WinARM64EC en una maquina que no ejecuta ARM64: TEST-007 sin
       compilar (ROJO: compilaba y reventaba); P6b control: Win64 corre
    P7 add-deployfile de un .so en Android64: library\lib\arm64-v8a\ (guarda:
       la carpeta del apk sale ahora de la tabla)

  De tests\python\test_plataformas_1202.py. }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPlataformas1202 = class(TPrueba)
  strict private
    Plats: TJson;
    function LeeUno(const Ruta: string): string;
    procedure Par(out ASale1: TJson; out ASale2: TJson; const Nombre: string);
    function ParTodo(const Nombre: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TPlataformas1202.LeeUno(const Ruta: string): string;
begin
  Result := Crudo(Ruta);
end;

procedure TPlataformas1202.Par(out ASale1: TJson; out ASale2: TJson; const Nombre: string);
begin
  var P := Plats[Nombre];
  ASale1 := P['needsSDKForBuild'];
  ASale2 := P['needsProfileForDeploy'];
end;

function TPlataformas1202.ParTodo(const Nombre: string): TArray<string>;
begin
  var V1: TJson;
  var V2: TJson;
  Par(V1, V2, Nombre);
  Result := [V1.Txt, V2.Txt];
end;

{ GetMachineTypeAttributes, el juez del servidor (1 = UserEnabled); un Windows sin esa funcion es x86/x64. }
function EjecutaArm64: Boolean;
var
  Pregunta: function(AMaquina: Word; out AAtributos: DWORD): HRESULT; stdcall;
  Atributos: DWORD;
begin
  Pregunta := GetProcAddress(GetModuleHandle('kernel32.dll'), 'GetMachineTypeAttributes');
  Result := Assigned(Pregunta) and (Pregunta($AA64, Atributos) = S_OK) and (Atributos and 1 <> 0);
end;

procedure TPlataformas1202.Mide;
var
  Arm64: Boolean;
begin
  // dos perfiles FALSOS en un APPDATA de prueba: uno de Linux y uno de Windows
  var AD := AppdataPerfil(Base, 'linux-p', '127.0.0.1', 'Linux64');
  var Host := '127.0.0.1';
  AppdataPerfil(Base, 'win-p', '127.0.0.1', 'Win64');
  Arranca(['APPDATA=' + AD, 'DELPHI_MCP_REMOTE_HOSTS=' + Host, 'DELPHI_MCP_ALLOW_TESTS=1'], 300);
  var Proy := Jaula + '\fmx';
  var Dproj := Proy + '\PFmx.dproj';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'PFmx', 'dir', Proy], 120);
  Check('fixture: el proyecto FMX', not Fallo(R) and TFile.Exists(Dproj), Copy(R, 1, 200));
  for var Plat in ['Android64', 'Linux64'] do
  begin
    R := Llama('delphi_config', ['project', Dproj, 'command', 'add-platform', 'platform', Plat]);
    Check(Format('fixture: add-platform %s', [Plat]), not Fallo(R), Copy(R, 1, 200));
  end;
  // P1
  R := Llama('delphi_config', ['project', Dproj, 'command', 'view', 'section', 'platforms']);
  Plats := PorClave(TJson.De(R)['platforms'].Lista, 'name');
  Check('P1 view: Android64 lleva SDK y NO perfil para desplegar (despliega por adb)',
    Iguales(ParTodo('Android64'), ['true', 'false']),
    Dice([Junta(ParTodo('Android64')), Copy(R, 1, 300)]));
  Check('P1 control: Linux64 SDK y perfil, Win64 perfil y no SDK (1.30)',
    Iguales(ParTodo('Linux64'), ['true', 'true']) and
    Iguales(ParTodo('Win64'), ['false', 'true']),
    Dice([Junta(ParTodo('Linux64')), Junta(ParTodo('Win64'))]));
  // P2
  var Antes := LeeUno(Dproj);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Android64', 'profile', 'linux-p']);
  Check('P2 set-profile en Android64: CFG-123 y el .dproj intacto', Rechazado(R) and
    Es(R, SR_CONFIG_PROFILE_SIN_PASERVER_FMT) and (LeeUno(Dproj) = Antes), Copy(R, 1, 250));
  // P3
  R := Llama('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Linux64', 'profile', 'win-p']);
  Check('P3 set-profile Linux64 con un perfil de Windows: CFG-124 con el que sirve, .dproj intacto', Rechazado(R) and
    Es(R, SR_CONFIG_PROFILE_OTRO_SISTEMA_FMT) and R.Contains('linux-p') and (LeeUno(Dproj) = Antes), Copy(R, 1, 300));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'set-profile', 'platform', 'Linux64', 'profile', 'linux-p']);
  Check('P3b control: el perfil de Linux SI se fija en Linux64 (CFG-014)', Abre(R, SN_CONFIG_PROFILE_PUESTO_FMT) and
    LeeUno(Dproj).Contains('<Profile>linux-p</Profile>'), Copy(R, 1, 250));
  // P4
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Android64', 'target', 'Deploy', 'profile', 'linux-p'], 600);
  Check('P4 Deploy Android64 con profile=: CFG-123 antes de compilar', Es(R, SR_CONFIG_PROFILE_SIN_PASERVER_FMT) and
    not R.Contains('"exitCode"'), Copy(R, 1, 250));
  // P5
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'target', 'Deploy', 'profile', 'win-p'], 600);
  Check('P5 Deploy Linux64 con un perfil de Windows: CFG-124 antes de compilar', Es(R, SR_CONFIG_PROFILE_OTRO_SISTEMA_FMT) and
    not R.Contains('"exitCode"'), Copy(R, 1, 250));
  // P7
  var So := Proy + '\libextra.so';
  EscribeCrudo(So, #127'ELF');
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Android64', 'path', So]);
  var Dep := Proy + '\PFmx.deployproj';
  var ElTexto: string;
  if TFile.Exists(Dep) then
    ElTexto := TextoUtf8(Dep)
  else
    ElTexto := '';
  // en la entrada de ESE fichero, en el .dproj (donde la escribe add-deployfile): la cadena ya la pone la del ProjectOutput
  // (libPFmx.so) en el .deployproj, y buscada alli pasaba fuera donde fuera libextra.so (revisor de baterias de la 1.27)
  ElTexto := TextoUtf8(Dproj);
  var I := ElTexto.IndexOf('libextra.so');
  var Bloque: string;
  if I >= 0 then
    Bloque := ElTexto.Substring(ElTexto.LastIndexOf('<DeployFile'),
      ElTexto.IndexOf('</DeployFile>', I) - (ElTexto.LastIndexOf('<DeployFile')))
  else
    Bloque := '';
  Check('P7 add-deployfile de un .so en Android64: a library\lib\arm64-v8a\ del apk', not Fallo(R) and
    Bloque.Contains('library\lib\arm64-v8a\'), IfThen(Bloque <> '', Bloque, Copy(R, 1, 250)));
  // P6
  var Test := Jaula + '\ptest';
  var Tdproj := Test + '\PArm.dproj';
  R := Llama('delphi_create', ['kind', 'project-test', 'name', 'PArm', 'dir', Test], 120);
  Check('fixture: el proyecto de tests', not Fallo(R) and TFile.Exists(Tdproj), Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', Tdproj, 'command', 'add-platform', 'platform', 'WinARM64EC']);
  Check('fixture: add-platform WinARM64EC', not Fallo(R), Copy(R, 1, 200));
  // lo que dice Windows de ARM64 en esta maquina (GetMachineTypeAttributes, el juez del servidor; 1 = UserEnabled)
  Arm64 := EjecutaArm64;
  if Arm64 then
    Writeln('NOTA P6 sin medir: esta maquina ejecuta ARM64, WinARM64EC SI corre aqui')
  else
  begin
    R := Llama('delphi_test', ['command', 'run', 'project', Tdproj, 'platform', 'WinARM64EC'], 600);
    Check('P6 delphi_test WinARM64EC en una maquina que no ejecuta ARM64: TEST-007 sin compilar',
      Es(R, SR_TEST_PLATFORM_FMT) and not R.Contains('"binary"') and not R.Contains('"exitCode"'), Copy(R, 1, 250));
  end;
  R := Llama('delphi_test', ['command', 'run', 'project', Tdproj, 'platform', 'Win64'], 600);
  Check('P6b control: Win64 compila y corre aqui', TJson.De(R)['result'].Txt = 'pass', Copy(R, 1, 250));
end;

initialization
  Apunta('plataformas_1202', 'plataformas por la tabla y los jueces 1202', TPlataformas1202);

end.
