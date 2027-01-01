unit Bat.EntornoHijos127;

{ Colaterales de A1 de la 1.27: lo que el servidor lanza no hereda su configuracion del entorno.

  EntornoSinConfiguracion (Lsp.Sandbox) es el bloque de entorno sin las DELPHI_MCP_*: en modo consola
  alli pueden ir el token (DELPHI_MCP_TOKEN, DELPHI_MCP_READONLY_TOKEN) y los ajustes del servidor. Lo
  usaban msbuild, git y los contenedores; paclient, adb y su demonio, reg.exe y el motor DelphiLSP
  heredaban el entorno ENTERO (CreateProcessConHandles con entorno nil, medido en el fuente el
  3-nov-2026; el servicio no tiene DELPHI_MCP_* en su entorno, asi que en produccion no llegaba nada).
  Ahora un entorno sin dar es ese bloque: lo da EntornoDelHijo (Lsp.Sandbox), y lo preguntan los cuatro que
  lanzan (RunCore y RunDetached de Lsp.BuildRunner, el motor en Lsp.Transport.Process, el contenedor);
  Lsp.ProcessLaunch no puede llevarla (la enlaza McpRunJob). Esta bateria mide RunCore (paclient); la fila
  "un lanzamiento sin EntornoDelHijo" de test_paisaje vigila los demas.

    H1 paclient (un falso que vuelca lo que ve) no ve ninguna DELPHI_MCP_*, ni el token (ROJA contra
       la 1.26.1)
    H2 control: si ve una variable normal del entorno (MCP_STUB_SONDA): el entorno se hereda, sin lo
       nuestro

  De tests\python\test_entorno_hijos_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  PROF = 'sonda127';

type
  TEntornoHijos127 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TEntornoHijos127.Mide;
begin
  var Volcado := Base + '\volcado.json';
  // el de mentira, que solo vuelca los NOMBRES de lo que ve (nunca valores)
  var Stub := PaclientFalso;
  var Ad := AppdataPerfil(Base, PROF, '127.0.0.1');
  var Host := '127.0.0.1';
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS='];
  Env := Env + ['DELPHI_MCP_ROOTS=' + Jaula];
  Env := Env + ['DELPHI_MCP_PACLIENT=' + Stub];
  Env := Env + ['APPDATA=' + Ad];
  Env := Env + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  Env := Env + ['DELPHI_MCP_SONDA_127=centinela'];
  Env := Env + ['DELPHI_MCP_TOKEN=tokenCentinela127'];
  Env := Env + ['MCP_STUB_VOLCADO=' + Volcado];
  Env := Env + ['MCP_STUB_SONDA=1'];
  Arranca(Env);
  var R := Llama('delphi_paserver', ['command', 'test-connection', 'profile', PROF]);
  var Vio := TJson.De(TalCual(Volcado));
  Check('fixture: paclient (el falso) corrio y volco lo que ve', Vio.EsLista, Copy(R, 1, 300));
  var Nuestras := LosQue(Vio.Textos, function(const K: string): Boolean
begin
  Result := K.StartsWith('DELPHI_MCP_');
end);
  Check('H1 paclient no ve ninguna DELPHI_MCP_* del servidor, ni el token', Vio.EsLista and (Nuestras = nil), Junta(Nuestras));
  Check('H2 control: si ve una variable normal del entorno (MCP_STUB_SONDA)', Vio.Trae('MCP_STUB_SONDA'), Vio.Txt);
end;

initialization
  Apunta('entorno_hijos_127', 'lo que el servidor lanza no hereda su configuracion del entorno 1.27 (A1)', TEntornoHijos127);

end.
