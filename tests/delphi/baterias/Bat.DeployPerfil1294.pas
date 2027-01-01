unit Bat.DeployPerfil1294;

{ 1.29.4 (DP): toda respuesta de un Deploy dice con que perfil fue y de donde salio, tambien cuando falla.

  Un agente desplego 8 veces sin profile= y las 8 fallaron con E0003 contra el host del perfil que el IDE tiene por
  defecto para Linux64; ninguna respuesta decia que perfil uso ni de donde salio (profile y profileSource solo iban
  con el exito), y en 4 la llamada siguiente volvio a ir sin profile (15-22 nov 2026). Un perfil falso con el
  paclient de verdad: msbuild compila, llega al Deploy y falla en la conexion. Ese paclient no lee el APPDATA de la
  bateria y va a localhost:64211 (medido el 18-dic-2026, W26 de la 1.35): antes se mide que ahi no escucha nadie
  (mc.paclient_del_ide_sin_destino); si escucha, el proyecto no compila y P1/P2 caen con el motivo dicho.

    P1 Deploy SIN profile= de un proyecto con su <Profile> (set-profile): falla en la conexion y dice profile=<el
       suyo>, profileSource=project y, en profileNote, de donde salio y los perfiles de Linux64 (ROJO contra la 1.29.3)
    P2 Deploy CON profile=: falla igual y dice profile=<ese> y profileSource=call, sin profileNote (lo nombro el agente)
    P3 control: un Build, que no despliega, no lleva profile ni profileSource

  De tests\python\test_deploy_perfil_1294.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDeployPerfil1294 = class(TPrueba)
  strict private
    P: string;
    procedure Build(out ASale1: string; out ASale2: TJson; const Extra: array of const);
    function FalloDeConexion(const R: TJson): Boolean;
  public
    procedure Mide; override;
  end;

procedure TDeployPerfil1294.Build(out ASale1: string; out ASale2: TJson; const Extra: array of const);
begin
  var Args := Obj(['project', P, 'platform', 'Linux64', 'config', 'Debug']);
  Anade(Args, Extra);
  var T := Llama('delphi_build', Args, 600);
  ASale1 := T;
  ASale2 := TJson.De(T);
end;

function TDeployPerfil1294.FalloDeConexion(const R: TJson): Boolean;
begin
  Result := R['success'].No and Alguno(R['errors'].Textos, function(const E: string): Boolean
begin
  Result := E.Contains('E0003');
end);
end;

procedure TDeployPerfil1294.Mide;
begin
  var Perfil := Format('mcp-dp1294-%d', [Integer(GetCurrentProcessId)]);
  var Appd := AppdataPerfil(Base, Perfil, '192.0.2.1', 'Linux64');
  var Host := '192.0.2.1';
  P := Jaula + '\Perfil\Perfil.dproj';
  Arranca(['APPDATA=' + Appd, 'DELPHI_MCP_REMOTE_HOSTS=' + Host, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS=' + P], 600);
  Llama('delphi_create', ['kind', 'project-console', 'dir', ExtractFileDir(P), 'name', 'Perfil']);
  Llama('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project', P]);
  if not PaclientDelIdeSinDestino(P, 'P1/P2 miden el fallo de conexion del caso de campo') then
    NoCompila(P);
  var T := Llama('delphi_config', ['command', 'set-profile', 'platform', 'Linux64', 'profile', Perfil, 'project', P]);
  Check('fixture: el proyecto lleva su perfil (set-profile)', not Fallo(T), Copy(T, 1, 300));
  var R: TJson;
  Build(T, R, ['target', 'Deploy']);
  Check('P1 fixture: el Deploy sin profile= llega a msbuild y falla en la conexion (E0003)', FalloDeConexion(R),
    Copy(T, 1, 600));
  var Nota := IfThen(R['profileNote'].Algo, R['profileNote'].Txt, '');
  // el fragmento de donde salio, compuesto como lo compone el servidor (un SF_ no lleva etiqueta)
  var DeDonde := Format(SF_BUILD_PERFIL_DEL_PROYECTO_FMT, [Perfil, 'Linux64']);
  Check(Format('P1 dice el perfil y de donde salio: profile=%s, profileSource=project (ROJO contra la 1.29.3)', [Perfil]),
    (R['profile'].Txt = Perfil) and (R['profileSource'].Txt = 'project'), Dice([R['profile'].Txt, R['profileSource'].Txt]));
  Check('P1 ...y profileNote: que lo puso el proyecto (set-profile) y los perfiles de Linux64',
    Es(Nota, SN_BUILD_DEPLOY_PERFIL_SIN_RESPUESTA_FMT) and Nota.Contains(DeDonde) and Nota.Contains('Linux64: ') and
    (EnDos(Nota, 'Linux64: ')[High(EnDos(Nota, 'Linux64: '))]).Contains(Perfil), Copy(Nota, 1, 500));
  Build(T, R, ['target', 'Deploy', 'profile', Perfil]);
  Check('P2 fixture: el Deploy con profile= falla igual en la conexion', FalloDeConexion(R), Copy(T, 1, 600));
  Check(Format('P2 profile=%s, profileSource=call, y sin profileNote: lo nombro el agente', [Perfil]),
    (R['profile'].Txt = Perfil) and (R['profileSource'].Txt = 'call') and not R.Trae('profileNote'),
    Dice([R['profile'].Txt, R['profileSource'].Txt, R['profileNote'].Txt]));
  Build(T, R, ['target', 'Build']);
  Check('P3 control: un Build no lleva profile ni profileSource', R.Algo and not R.Trae('profile') and
    not R.Trae('profileSource'), Copy(T, 1, 400));
end;

initialization
  Apunta('deploy_perfil_1294', 'el perfil de un Deploy, tambien cuando falla 1.29.4 (DP)', TDeployPerfil1294);

end.
