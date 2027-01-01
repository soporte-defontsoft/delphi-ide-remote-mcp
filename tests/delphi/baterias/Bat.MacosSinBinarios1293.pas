unit Bat.MacosSinBinarios1293;

{ A un destino macOS no se le sube un binario de Linux (revisor del paisaje de la 1.29.3).

  Los binarios que viajan con el servidor (node\McpRunJob, el lanzador de remote-run y kill, y node\McpDesktopNode,
  el nodo de delphi_desktop) son ELF de Linux y .exe de Windows. EL nombrador (Lsp.RemoteRun.EmpaquetadoConElServidor)
  los nombraba por la extension del ejecutable del destino, y la de macOS es '' como la de Linux: a un perfil OSX64 le
  subia el ELF de Linux (medido con el paclient falso y su log, sonda_macos del 21-nov-2026: remote-run puso
  node\McpRunJob con flag 3, y delphi_desktop puso node\McpDesktopNode). Ahora ese nombrador no da binario a un
  sistema para el que la distribucion no lo trae, y cada camino lo dice con su texto.

    M1 remote-run con un perfil OSX64: RUN-037, que nombra el perfil y la plataforma, y NADA subido (ROJO sin el arreglo)
    M1b ...y ese trabajo no queda en la lista de los que valen para kill y output (RUN-021 dice que no hay ninguno)
    M2 delphi_desktop screenshot con un perfil OSX64: DESK-021 (no hay nodo empaquetado para ese sistema) y NADA
       subido (ROJO sin el arreglo)
    M3 control: con un perfil Linux64, remote-run sube el lanzador ELF (node\McpRunJob)
    M4 control: con un perfil Linux64, delphi_desktop sube el nodo ELF (node\McpDesktopNode)

  Lo que el lanzador haria luego aqui (el stub corre su gemelo Win64) no se mide: solo que se sube y que no.

  De tests\python\test_macos_sin_binarios_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TMacosSinBinarios1293 = class(TPrueba)
  strict private
    LOG: string;
    Scratch: string;
    Vistas: Integer;
    function Subidas: TArray<string>;
    procedure SinNodoEnElDestino;
    function Sube(const Puts: TArray<string>; const Binario: string): Boolean;
  public
    procedure Mide; override;
  end;

{ Los --put que el servidor le pidio al paclient desde la ultima vez (cada uno, su linea del log). }
function TMacosSinBinarios1293.Subidas: TArray<string>;
begin
  var LasLineas: TArray<string>;
  if Existe(LOG) then
    LasLineas := Lineas(TextoUtf8(LOG))
  else
    LasLineas := nil;
  var Nuevas := Copy(LasLineas, Vistas, MaxInt);
  Vistas := Length(LasLineas);
  Result := LosQue(Nuevas, function(const X: string): Boolean
begin
  Result := X.Contains('--put');
end);
end;

{ El paclient falso no distingue perfiles (un destino para los dos): el nodo que subiera un paso, con su sello, haria que el siguiente lo viera al dia y no subiera nada, y el control saldria rojo (o un rechazo verde) por el orden. Cada paso de delphi_desktop empieza sin nodo en el destino. }
procedure TMacosSinBinarios1293.SinNodoEnElDestino;
begin
  Borra(Scratch + '\McpDesktopNode');
end;

{ True si alguno de esos --put sube node\<binario> (exacto: McpRunJob no es McpRunJob.exe). }
function TMacosSinBinarios1293.Sube(const Puts: TArray<string>; const Binario: string): Boolean;
begin
  var Marca := 'node\' + Binario + ',';
  Result := Alguno(Puts, function(const P: string): Boolean
begin
  Result := P.Contains(Marca);
end);
end;

procedure TMacosSinBinarios1293.Mide;
begin
  var Serverdir := ExtractFileDir(Exe);
  // los cuatro: se mide lo que SUBE a un destino macOS, donde nada corre
  NodoJunto(Serverdir, NODOS);
  Scratch := Base + '\scratch';
  CreaCarpeta(Scratch + '\Saluda');
  // lo que espera el stub a que el trabajo remate (ver test_remoterun): poco, aqui no se mide el trabajo
  EscribeDos(Scratch + '\_espera', '2');
  var Prjdir := Base + '\proj';
  CreaCarpeta(Prjdir);
  var Dproj := Prjdir + '\Saluda.dproj';
  Escribe(Dproj, Crlf('<Project/>'));
  var Stub := PaclientFalso;
  LOG := ExtractFileDir(Stub) + '\paclient.log';
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS='];
  Env := Env + ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_PACLIENT=' + Stub, 'MCP_STUB_SCRATCH=' + Scratch, 'MCP_STUB_LOG=' +
    LOG, 'MCP_STUB_RUNJOB_EXE=' + Serverdir + '\node\McpRunJob.exe', 'DELPHI_MCP_ALLOW_REMOTE_RUN=1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Dproj, 'DELPHI_MCP_DESKTOP_HOSTS=*'];
  var PerfilMAC := 'perfil-mac';
  var PerfilLinux := 'perfil-linux';
  var Ad := AppdataPerfil(Base, PerfilMAC, '127.0.0.1', 'OSX64');
  var Host := '127.0.0.1';
  AppdataPerfil(Base, PerfilLinux, '127.0.0.1', 'Linux64');
  Env := Env + ['APPDATA=' + Ad];
  Env := Env + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  Arranca(Env, 180);
  Vistas := 0;
  var R := Llama('delphi_paserver', ['command', 'remote-run', 'profile', PerfilMAC, 'project', Dproj, 'timeoutms', 5000]);
  var P := Subidas;
  Check('M1 remote-run con un perfil OSX64: RUN-037 con el perfil y la plataforma, y nada subido (ROJO sin el arreglo: ' +
      'subia node\McpRunJob, el ELF de Linux)', Es(R, SR_REMOTERUN_SIN_LANZADOR_FMT) and R.Contains(PerfilMAC) and
    R.Contains('OSX64') and (P = nil), Dice([Copy(R, 1, 300), Junta(P)]));
  // ...y un trabajo que no se lanzo no queda entre los que valen para kill y output (D32): se apuntaba ANTES de mirar el
  // lanzador
  R := Llama('delphi_paserver', ['command', 'output', 'profile', PerfilMAC, 'project', Dproj, 'job', TRABAJO_AJENO]);
  Check('M1b ...y no deja un trabajo en la lista de los que valen (RUN-021: ninguno) (ROJO sin el arreglo)',
    Es(R, SR_REMOTERUN_JOB_AJENO_FMT) and R.Contains((TrozosDeFormato(SF_REMOTERUN_NINGUN_TRABAJO)[0]).Trim), Copy(R, 1, 400));
  SinNodoEnElDestino;
  R := Llama('delphi_desktop', ['command', 'screenshot', 'profile', PerfilMAC], 120);
  P := Subidas;
  Check('M2 delphi_desktop con un perfil OSX64: DESK-021 y nada subido (ROJO sin el arreglo: subia node\McpDesktopNode, ' +
      'el ELF de Linux)', Es(R, SR_ADBLINUX_NONODE) and (P = nil), Dice([Copy(R, 1, 300), Junta(P)]));
  R := Llama('delphi_paserver', ['command', 'remote-run', 'profile', PerfilLinux, 'project', Dproj, 'timeoutms', 5000]);
  P := Subidas;
  Check('M3 control: con un perfil Linux64, remote-run sube el lanzador ELF', Sube(P, 'McpRunJob') and
    not Es(R, SR_REMOTERUN_SIN_LANZADOR_FMT), Dice([Copy(R, 1, 300), Junta(P)]));
  SinNodoEnElDestino;
  R := Llama('delphi_desktop', ['command', 'screenshot', 'profile', PerfilLinux], 120);
  P := Subidas;
  Check('M4 control: con un perfil Linux64, delphi_desktop sube el nodo ELF', Sube(P, 'McpDesktopNode') and
    not Es(R, SR_ADBLINUX_NONODE), Dice([Copy(R, 1, 300), Junta(P)]));
  RecogeHuellas;
end;

initialization
  Apunta('macos_sin_binarios_1293', 'a macOS no se le sube un binario de Linux 1.29.3', TMacosSinBinarios1293);

end.
