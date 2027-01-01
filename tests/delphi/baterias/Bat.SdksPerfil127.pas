unit Bat.SdksPerfil127;

{ A7 de la 1.27: una bateria no deja carpetas de sus perfiles en la de SDKs de la maquina.

  Medido el 3-nov-2026: en Documents\Embarcadero\Studio\SDKs hay carpetas vacias con los nombres de los
  perfiles de las baterias (x, perfil, linux-p, win-p, mcp-e2e-noprof...). paclient deja una carpeta
  VACIA con el nombre del perfil al usarlo (Mcp.Tools.PAServer, medido el 22-sep-2026), y no mira el
  APPDATA falso de la bateria (mc.appdata_perfil, medido el 9-oct-2026): darle otro entorno no la
  aparta. Ahora mc.appdata_perfil apunta la carpeta de cada perfil que NO estaba, y mc.fin la recoge si
  sigue vacia. Las que ya estaban son del operador y no se tocan.

  Un perfil con un nombre que no existe y el host de pruebas 192.0.2.1 (TEST-NET-1: nada responde), con
  el paclient de VERDAD: ningun PAServer real se toca.

    S1 test-connection con ese perfil: paclient deja SDKs\<perfil> (premisa: la causa, medida)
    S2 mc.recoge_huellas() se la lleva (la que deja una bateria)
    S3 una que ya estaba no se toca: una carpeta plantada antes con otro nombre sigue ahi

  De tests\python\test_sdks_perfil_127.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba;

type
  TSdksPerfil127 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TSdksPerfil127.Mide;
begin
  var Sdks := CarpetaSdks;
  var Perfil := Format('mcp-a7-%d', [Integer(GetCurrentProcessId)]);
  var Huella := Sdks + '\' + Perfil;
  Check('fixture: la carpeta del perfil no existe antes', not EstaElNombre(Huella), Huella);
  // S3: una "del operador", plantada ANTES de apuntar el perfil, con el mismo mecanismo
  var YAEstaba := Format('mcp-a7-estaba-%d', [Integer(GetCurrentProcessId)]);
  CreaCarpeta(Sdks + '\' + YAEstaba);
  // desde aqui, la plantada es de esta bateria y se quita pase lo que pase (revisor del paisaje de la 1.27)
  try
    var Ad2 := AppdataPerfil(Base + '\otro', YAEstaba, '192.0.2.1');
    var Ad := AppdataPerfil(Base, Perfil, '192.0.2.1');
    var Host := '192.0.2.1';
    Arranca(['APPDATA=' + Ad, 'DELPHI_MCP_REMOTE_HOSTS=' + Host], 180);
    var R := Llama('delphi_paserver', ['command', 'test-connection', 'profile', Perfil], 120);
    var S1 := TDirectory.Exists(Huella);
    Check('S1 test-connection con un perfil de bateria: paclient deja SDKs\<perfil>', S1, Copy(R, 1, 300));
    RecogeHuellas;
    // (sin S1 no hay nada que recoger: S2 no puede pasar por eso; revisor de baterias de la 1.27)
    Check('S2 mc.recoge_huellas() se lleva la carpeta que dejo la bateria', S1 and not EstaElNombre(Huella), Huella);
    Check('S3 la que ya estaba no se toca', TDirectory.Exists(Sdks + '\' + YAEstaba), YAEstaba);
  finally
    RecogeHuellas;
    // la plantada para S3 es de esta bateria: se quita aqui, a mano y solo ella
    if TDirectory.Exists(Sdks + '\' + YAEstaba) then
      QuitaCarpeta(Sdks + '\' + YAEstaba);
  end;
end;

initialization
  Apunta('sdks_perfil_127', 'una bateria no deja carpetas de sus perfiles en la de SDKs 1.27 (A7)', TSdksPerfil127);

end.
