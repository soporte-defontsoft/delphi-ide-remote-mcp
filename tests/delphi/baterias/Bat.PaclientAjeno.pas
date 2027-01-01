unit Bat.PaclientAjeno;

{ paclient contra un PAServer que no es el suyo (1.16.0).

  Una maquina puede tener un PAServer por Delphi, cada uno en su puerto (el
  Zorin de David: el de la 13.1 y el de la 13.2), y cada Delphi tiene que usar
  su paclient. Si un perfil apunta al puerto del otro, paclient rechaza la
  conexion con su texto crudo (leido de paclient.exe 37.1.10.6): "Platform
  Assistant Server version mismatch - expecting version 'X'", o "Profile
  platform (A) does not match remote/host machine platform (B)". Desde la
  1.16.0 todo lo que llama a paclient pasa por UN helper
  (Lsp.RemoteRun.Paclient) que anade que hacer (PAS-056 / PAS-057); antes
  test-connection, get-sdk y add-profile lo lanzaban a mano.

  Sin PAServer: paclient es un .cmd FALSO (DELPHI_MCP_PACLIENT, como
  test_remoterun) que imprime esos textos y sale con 1. Los textos salen del
  recurso del paclient INSTALADO (paclientcore370.bpl del IDE), no de una copia
  escrita aqui: si una version nueva de paclient los cambia, A1-A4 se ponen
  rojos en vez de seguir verdes con la frase vieja. Medido el 2-nov-2026 (forma
  22 de la 1.26): ninguno de los dos lleva codigo, solo estan en ingles (el IDE
  no trae paclient traducido) y son iguales en 37.1.10.6 y 37.2.11.2.

    A0  los dos formatos estan en el paclient instalado

    A1  test-connection: PAServer de otro Delphi -> PAS-056 con la version
    A2  test-connection: perfil de otra plataforma -> PAS-057
    A3  get-sdk (su comprobacion de conexion) -> PAS-056
    A4  remote-run (la subida del .job y de McpRunJob) -> PAS-056
    A5  control: un paclient que conecta (sale con 0) no lleva aviso

  Mutante: el binario de antes del helper (o el helper sin AvisoDePaclient):
  A1-A4 rojos.

  De tests\python\test_paclient_ajeno.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PERFIL = 'x';

type
  TPaclientAjeno = class(TPrueba)
  strict private
    AD: string;
    Host: string;
    function FormatoDePaclient(const Principio: string): string;
    function Stub(const Nombre: string; const Linea: string; Codigo: Integer): string;
    function Servidor(const Paclient: string): TCliente;
    function Con_(const Paclient: string; const Args: array of const; Plazo: Integer = 0): string;
  public
    procedure Mide; override;
  end;

{ La cadena de recurso de paclient que empieza por PRINCIPIO, tal cual (con sus %s): la tabla de cadenas guarda cada una tras su longitud, un WORD, y se lee con ella. El paquete, el de ESTA instalacion: paclientcore + el sufijo de sus paquetes (mc.sufijo_del_ide, del compilador de su bin), no el 370 a mano. }
function TPaclientAjeno.FormatoDePaclient(const Principio: string): string;
begin
  var Todo := Crudo(RaizInstalada + '\bin\paclientcore' + SufijoDelIde + '.bpl');
  Result := '';
  // a mano y no con un decodificador: el paquete entero no es un texto valido
  var I := Todo.IndexOf(AUtf16(Principio));
  if I > 1 then
    Result := DeUtf16(Todo.Substring(I, 2 * (Ord(Todo[I - 1]) + 256 * Ord(Todo[I]))));
end;

function TPaclientAjeno.Stub(const Nombre: string; const Linea: string; Codigo: Integer): string;
begin
  var P := Base + '\' + Nombre + '.cmd';
  Escribe(P, '@echo off'#13#10 + IfThen((Linea <> ''), Format('echo %s'#13#10, [Linea]), '') +
    Format('exit /b %d'#13#10, [Codigo]), Ansi);
  Result := P;
end;

function TPaclientAjeno.Servidor(const Paclient: string): TCliente;
begin
  Result := Arranca(['APPDATA=' + AD, 'DELPHI_MCP_REMOTE_HOSTS=' + Host, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS=all', 'DELPHI_MCP_PACLIENT=' + Paclient], 300);
end;

function TPaclientAjeno.Con_(const Paclient: string; const Args: array of const; Plazo: Integer = 0): string;
begin
  var S := Servidor(Paclient);
  Result := S.Call('delphi_paserver', Args, Plazo);
  Cierra(S);
end;

procedure TPaclientAjeno.Mide;
begin
  // remote-run sube el lanzador que el servidor lleva en node\ junto a su exe (como test_remoterun): sin el, RUN-011 antes de
  // llamar a paclient
  NodoJunto(ExtractFileDir(Exe));
  AD := AppdataPerfil(Base, PERFIL, '127.0.0.1', 'Linux64');
  Host := '127.0.0.1';
  var FMismatch := FormatoDePaclient('Connection refused. Platform Assistant Server version mismatch');
  var FPlataforma := FormatoDePaclient('Connection refused. Profile platform');
  Check('A0 los dos formatos estan en el paclient instalado (version que espera; plataforma del perfil y la de la maquina)',
    (Veces('%s', FMismatch) = 1) and (Veces('%s', FPlataforma) = 2), FMismatch + ' | ' + FPlataforma);
  // lo que diria ese paclient, con los valores en los huecos de SU formato (el leido arriba, de su juez)
  var Mismatch := TrozoDeFormato(FMismatch, 0, ['37.1.10.6']);
  var Plataforma := TrozoDeFormato(FPlataforma, 0, ['Linux64', 'Windows']);
  var STMismatch := Stub('mismatch', Mismatch, 1);
  var STPlat := Stub('plataforma', Plataforma, 1);
  var STOK := Stub('conecta', '', 0);
  var R := Con_(STMismatch, ['command', 'test-connection', 'name', PERFIL]);
  Check('A1 test-connection, PAServer de otro Delphi: PAS-056 con la version que espera',
    Es(R, SN_PACLIENT_OTRO_DELPHI_FMT) and R.Contains('37.1.10.6'), Copy(R, 1, 400));
  R := Con_(STPlat, ['command', 'test-connection', 'name', PERFIL]);
  Check('A2 test-connection, perfil de otra plataforma: PAS-057', Es(R, SN_PACLIENT_OTRA_PLATAFORMA_FMT) and
    R.Contains('Windows'), Copy(R, 1, 400));
  R := Con_(STMismatch, ['command', 'get-sdk', 'name', PERFIL], 300);
  Check('A3 get-sdk (su comprobacion de conexion): PAS-056', Es(R, SN_PACLIENT_OTRO_DELPHI_FMT), Copy(R, 1, 400));
  Arranca([], 300);
  Llama('delphi_create', ['kind', 'project-console', 'name', 'RR', 'dir', Jaula + '\RR']);
  Cierra(Srv);
  R := Con_(STMismatch, ['command', 'remote-run', 'name', PERFIL, 'project', Jaula + '\RR\RR.dproj', 'timeoutms', 5000]);
  Check('A4 remote-run (la subida del .job y de McpRunJob): PAS-056', Es(R, SN_PACLIENT_OTRO_DELPHI_FMT), Copy(R, 1, 400));
  R := Con_(STOK, ['command', 'test-connection', 'name', PERFIL]);
  // (revisor de baterias, 18-oct-2026) que CONECTO (PAS-026, connected=true): solo ausencias, un error cualquiera tambien
  // pasaba por "conecta"
  Check('A5 control: un paclient que conecta no lleva aviso', TJson.De(R)['connected'].Si and Es(R, SN_PASERVER_CONNECTED) and
    not Es(R, SN_PACLIENT_OTRO_DELPHI_FMT) and not Es(R, SN_PACLIENT_OTRA_PLATAFORMA_FMT), Copy(R, 1, 300));
end;

initialization
  Apunta('paclient_ajeno', 'paclient ajeno battery', TPaclientAjeno);

end.
