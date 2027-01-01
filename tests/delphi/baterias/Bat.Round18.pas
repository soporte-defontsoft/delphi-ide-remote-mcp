unit Bat.Round18;

{ E2E battery for v0.81.0-beta - hermes' P1.7: shared SHA-256 cache.

  delphi_fetch offset=0 hashed the whole file, then the /files download hashed
  it AGAIN before streaming, and delphi_run (retired 2026-09-23) hashed the exe too: one big zip was
  read end-to-end three times for a single download. Now one shared cache keyed
  by (path, mtime, size). The contract must be untouched:

    H1  fetch sha256 equals a locally computed sha256 (correctness)
    H2  /files X-File-SHA256 equals the fetch sha (shared, consistent)
    H3  changing the file changes the sha (the stamp invalidates the entry)
    H4  a repeat fetch of the unchanged file still answers the same sha

  De tests\python\test_round18.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba;

const
  TOKEN = 'bateria-workspace';

type
  TRound18 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound18.SitioDelExe: string;
begin
  Result := '';
end;

procedure TRound18.Mide;
var
  Body: string;
  ShaCabecera: string;
begin
  var BIG := Base + '\gordo.bin';
  // ~5 MB, above the 4 MB link threshold
  var Data1 := DupeString(Azar(1024), 5120);
  EscribeCrudo(BIG, Data1);
  var Port := PuertoLibre;
  // loopback: sin avisos del firewall
  // v0.98: o workspace o nada - la bateria presenta su token
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Base]));
  ArrancaHttp(Port, ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_BIND_IP=127.0.0.1']);
  var Host := Format('http://127.0.0.1:%d', [Port]);
  var Cli: TCliente := Cliente(Port, TOKEN, 120, 'round18');
  var Local1 := Sha256De(Data1);
  var J1 := TJson.Cargado(Cli.Call('delphi_fetch', ['path', BIG]));
  Check('H1 fetch sha256 == sha256 local', J1['sha256'].Txt = Local1, Dice([J1['sha256'].Txt, Local1]));
  var Dl := J1['download'];
  Check('H1b fichero grande responde enlace, no base64', (J1['bytes'].Num = 0) and (Dl.Txt <> ''), J1.Txt);
  var Bajado := PideSuelto(Host + Dl.Txt, TOKEN);
  ShaCabecera := Bajado.Cabecera('X-File-SHA256');
  Body := Bajado.Cuerpo;
  Check('H2 /files X-File-SHA256 == fetch sha y el contenido casa', (ShaCabecera = Local1) and (Sha256De(Body) = Local1),
    ShaCabecera);
  // H3: mutate the file - the stamp must invalidate the cached hash ensure a distinct mtime even on coarse filesystems
  Sleep(1100);
  var Data2 := DupeString(Azar(1024), 5120);
  EscribeCrudo(BIG, Data2);
  var Local2 := Sha256De(Data2);
  var J2 := TJson.Cargado(Cli.Call('delphi_fetch', ['path', BIG]));
  Check('H3 tras cambiar el fichero, sha nuevo y correcto (invalidacion)', (J2['sha256'].Txt = Local2) and
    (J2['sha256'].Txt <> Local1), Dice([J2['sha256'].Txt, Local2]));
  var J3 := TJson.Cargado(Cli.Call('delphi_fetch', ['path', BIG]));
  Check('H4 repetir sin cambios: mismo sha', J3['sha256'].Txt = Local2, J3['sha256'].Txt);
end;

initialization
  Apunta('round18', 'round-18 battery', TRound18);

end.
